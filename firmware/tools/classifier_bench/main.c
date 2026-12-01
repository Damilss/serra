/**
 * SPDX-License-Identifier: LicenseRef-Serra-Proprietary
 * Copyright (c) 2026 The Serra Authors. All rights reserved.
 *
 * date: 2026-11-14
 * file: main.c
 *
 * classifier_bench: runs the classifier on the board and reports over USB serial. the other
 * end is model/board_test.py. a standalone build with no radio code; everything runs in the
 * one main() loop on core 0.
 *
 * each time a program opens the port it prints a report, one "key value..." line each:
 *     init ok|failed
 *     arena <bytes used> <bytes reserved>
 *     heap <bytes the feature tables took>
 *     pattern <n> <5 scores, 0-255>     model output for fixed test input n (see fill_pattern)
 *     infer_us <min> <mean> <max>       over INFER_RUNS model runs
 *     features_us <per 20 ms frame>     feature extraction, averaged over 1 s of noise
 *     live
 * and then, from the mic, one line per 240 ms step and one per detection:
 *     w <level, tenths of dB> <ran model 0|1> <infer us> <5 scores>
 *     alert <class_id> <confidence> <peak_level> <blast_count>
 *
 * model/board_test.py and model/dev_ui.py parse these lines, so their format is fixed.
 */
#include <malloc.h>
#include <stdint.h>
#include <stdio.h>

#include "pico/stdio_usb.h"
#include "pico/stdlib.h"

#include "classifier.h"
#include "mic.h"

/**
 * PIN_SD - GPIO for the INMP441's SD (data) line
 * PIN_SCK - GPIO for the INMP441's SCK (bit clock) line
 *
 * docs/archive/pico-2w/classifier-interface.md (legacy Pico wiring): SD -> GP2, SCK -> GP3, WS -> GP4. WS isn't set here:
 * mic_init() puts it on PIN_SCK + 1.
 */
#define PIN_SD 2
#define PIN_SCK 3

/**
 * PATTERNS - how many fixed test inputs the report runs (see fill_pattern)
 */
#define PATTERNS 4

/**
 * INFER_RUNS - model runs timed for the "infer_us" line
 */
#define INFER_RUNS 20

/**
 * FEATURE_BYTES - one model input: 49 frames of 40 channels, one byte each
 */
#define FEATURE_BYTES (49 * 40)

/* state of lcg(); reseeded so every pattern and the noise are reproducible */
static uint32_t lcg_state;

/**
 * lcg - advance the linear congruential generator behind the test inputs
 *
 * model/board_test.py runs the same generator to build the same patterns.
 *
 * return: the new state; callers use its high bits.
 */
static uint32_t lcg(void) {
	lcg_state = lcg_state * 1664525u + 1013904223u;
	return lcg_state;
}

/**
 * fill_pattern - build fixed test input @n
 * @n: which pattern, 0 to PATTERNS - 1
 * @features: FEATURE_BYTES bytes to fill
 *
 * model/board_test.py builds the same ones; keep the two in step.
 *   0: silence   1: random bytes   2: random, quiet (0-63)
 *   3: quiet (0-31) with a loud band across channels 20-22, like a steady tone
 */
static void fill_pattern(int n, uint8_t *features) {
	lcg_state = 1u + (uint32_t)n;
	for (int i = 0; i < FEATURE_BYTES; i++) {
		uint8_t r = (uint8_t)(lcg() >> 24);
		int channel = i % 40;
		switch (n) {
		case 0:
			features[i] = 0;
			break;
		case 1:
			features[i] = r;
			break;
		case 2:
			features[i] = r & 0x3F;
			break;
		default:
			features[i] = channel >= 20 && channel <= 22 ? 220 : (r & 0x1F);
			break;
		}
	}
}

/**
 * report - print the startup report, from "init" through "live"
 * @ok: whether classifier_init() succeeded; if not, only "init failed" is printed
 * @heap_used: heap bytes classifier_init() took, for the "heap" line
 *
 * runs the fixed patterns, times INFER_RUNS inferences on pattern 1, then times feature
 * extraction on 1 s of noise. this feeds the classifier test audio, so the caller
 * re-initializes it afterwards.
 */
static void report(bool ok, size_t heap_used) {
	static uint8_t features[FEATURE_BYTES];
	static int32_t noise[256];
	classifier_stats_t stats;
	uint8_t scores[5];

	printf("init %s\n", ok ? "ok" : "failed");
	if (!ok) {
		return;
	}
	classifier_get_stats(&stats);
	printf("arena %lu %lu\n", (unsigned long)stats.arena_used, (unsigned long)stats.arena_size);
	printf("heap %u\n", (unsigned)heap_used);

	for (int n = 0; n < PATTERNS; n++) {
		fill_pattern(n, features);
		classifier_infer_features(features, scores);
		printf("pattern %d %u %u %u %u %u\n", n, scores[0], scores[1], scores[2], scores[3],
			   scores[4]);
	}

	uint32_t lo = UINT32_MAX, hi = 0, sum = 0;
	fill_pattern(1, features);
	for (int i = 0; i < INFER_RUNS; i++) {
		classifier_infer_features(features, scores);
		classifier_get_stats(&stats);
		uint32_t us = stats.last_infer_us;
		lo = us < lo ? us : lo;
		hi = us > hi ? us : hi;
		sum += us;
	}
	printf("infer_us %lu %lu %lu\n", (unsigned long)lo, (unsigned long)(sum / INFER_RUNS),
		   (unsigned long)hi);

	/* one second of noise at about -40 dBFS: 50 frames */
	lcg_state = 99;
	uint32_t t0 = time_us_32();
	for (int block = 0; block < 16000 / 256; block++) {
		for (int i = 0; i < 256; i++) {
			noise[i] = (int32_t)(lcg() >> 15) - 65536;
		}
		classifier_push(noise, 256);
	}
	printf("features_us %lu\n", (unsigned long)((time_us_32() - t0) / 50));
	/* 1 if the mic is on the bitstream fallback (see mic.h), 0 for normal I2S */
	printf("mic_bitstream %d\n", mic_is_bitstream() ? 1 : 0);
	printf("live\n");
}

/**
 * main - bring up USB stdio, the classifier and the mic, then run the bench loop
 *
 * the mic is read and the classifier fed whether or not anything is connected. when a
 * program opens the port, report() runs once; after that, while connected, each new
 * window prints a "w" line and each detection an "alert" line.
 *
 * return: never; the loop runs forever.
 */
int main(void) {
	static int32_t samples[256];
	classifier_result_t result;
	classifier_stats_t stats;
	uint32_t windows = 0, inferences = 0;
	bool connected = false;

	stdio_init_all();

	size_t heap_before = mallinfo().uordblks;
	bool ok = classifier_init(0);
	size_t heap_used = mallinfo().uordblks - heap_before;
	mic_init(PIN_SD, PIN_SCK);

	while (true) {
		if (stdio_usb_connected() != connected) {
			connected = !connected;
			if (connected) {
				sleep_ms(200); /* let the PC finish opening the port */
				report(ok, heap_used);
				/* the report fed the classifier test audio: start the live part clean */
				ok = classifier_init(0);
				/* drop the mic audio that queued up during the report */
				while (mic_read(samples, 256) > 0) {
				}
				classifier_get_stats(&stats);
				windows = stats.windows;
				inferences = stats.inferences;
			}
		}

		size_t n = mic_read(samples, 256);
		if (n == 0) {
			sleep_us(500);
			continue;
		}
		classifier_push(samples, n);
		bool alert = classifier_poll(&result);

		classifier_get_stats(&stats);
		if (connected && stats.windows != windows) {
			bool ran = stats.inferences != inferences;
			printf("w %d %d %lu %u %u %u %u %u\n", stats.level, ran,
				   ran ? (unsigned long)stats.last_infer_us : 0ul, stats.scores[0], stats.scores[1],
				   stats.scores[2], stats.scores[3], stats.scores[4]);
		}
		windows = stats.windows;
		inferences = stats.inferences;
		if (connected && alert) {
			printf("alert %u %u %d %u\n", result.class_id, result.confidence, result.peak_level,
				   result.blast_count);
		}
	}
}
