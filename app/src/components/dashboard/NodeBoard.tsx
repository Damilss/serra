// SPDX-License-Identifier: LicenseRef-Serra-Proprietary
// Copyright (c) 2026 The Serra Authors. All rights reserved.

// Schematic drawing of the SerraNode board (STM32U575 MCU, LoRa module and antenna, PDM microphone,
// battery connector), labelled with the node's mesh ID. Illustrative only: not a layout of the real PCB.

import { ANTENNA_TRACE } from '../brand/paths';

const MOSS = '#8FA397';
const INK = '#EEF1EC';
const mono = { fontFamily: 'JetBrains Mono Variable, JetBrains Mono, monospace' };

/** Short pin stubs around a square QFP package at (x, y) with side s. */
function qfpPins(x: number, y: number, s: number, n: number) {
  const step = s / (n + 1);
  const d: string[] = [];
  for (let i = 1; i <= n; i++) {
    const o = i * step;
    d.push(
      `M${x + o} ${y - 7} v7`,
      `M${x + o} ${y + s} v7`,
      `M${x - 7} ${y + o} h7`,
      `M${x + s} ${y + o} h7`,
    );
  }
  return d.join(' ');
}

export function NodeBoard({ tag }: { tag: string }) {
  const holes = [
    [14, 14],
    [496, 14],
    [14, 196],
    [496, 196],
  ];
  const swd = Array.from({ length: 5 }, (_, i) => 300 + i * 14);
  return (
    <svg
      viewBox="-20 -14 550 238"
      role="img"
      aria-label="SerraNode board: STM32U575 microcontroller, LoRa module and antenna, PDM microphone, battery connector"
    >
      <rect
        x="0"
        y="0"
        width="510"
        height="210"
        rx="10"
        fill="#14211c"
        stroke={MOSS}
        strokeOpacity=".55"
        strokeWidth="2"
      />
      <g id="holes">
        {holes.map(([cx, cy]) => (
          <circle
            key={`${cx}-${cy}`}
            cx={cx}
            cy={cy}
            r="5"
            fill="none"
            stroke={MOSS}
            strokeOpacity=".6"
            strokeWidth="2"
          />
        ))}
      </g>
      {/* battery connector (2-pin) on the left edge */}
      <rect
        x="-14"
        y="78"
        width="46"
        height="54"
        rx="4"
        fill="#0D1512"
        stroke={MOSS}
        strokeOpacity=".7"
        strokeWidth="2"
      />
      <rect x="-2" y="92" width="10" height="10" rx="2" fill="none" stroke={MOSS} strokeOpacity=".7" />
      <rect x="-2" y="108" width="10" height="10" rx="2" fill="none" stroke={MOSS} strokeOpacity=".7" />
      <text x="9" y="148" textAnchor="middle" {...mono} fontSize="9" letterSpacing=".8" fill={MOSS}>
        BATT
      </text>
      {/* status LED */}
      <circle cx="78" cy="52" r="5" fill={INK} id="led" />
      <text x="78" y="38" textAnchor="middle" {...mono} fontSize="9" letterSpacing=".8" fill={MOSS}>
        LED
      </text>
      {/* PDM microphone: metal lid with the acoustic port */}
      <rect
        x="64"
        y="116"
        width="44"
        height="40"
        rx="5"
        fill="#1B2B24"
        stroke={MOSS}
        strokeOpacity=".6"
        strokeWidth="2"
      />
      <circle cx="86" cy="136" r="7" fill="#0D1512" stroke={MOSS} strokeOpacity=".6" strokeWidth="1.5" />
      <text x="86" y="174" textAnchor="middle" {...mono} fontSize="9" letterSpacing=".8" fill={MOSS}>
        PDM MIC
      </text>
      {/* traces: mic and MCU to the radio */}
      <path
        d="M108 128 H142 M108 144 H142 M258 88 H300 M258 100 H300 M258 112 H300 M258 124 H300"
        stroke={MOSS}
        strokeOpacity=".35"
        strokeWidth="1.5"
      />
      {/* STM32U575 in a QFP package */}
      <path d={qfpPins(150, 56, 100, 9)} stroke={MOSS} strokeOpacity=".55" strokeWidth="2" />
      <rect
        x="150"
        y="56"
        width="100"
        height="100"
        rx="4"
        fill="#0D1512"
        stroke={MOSS}
        strokeOpacity=".6"
        strokeWidth="1.5"
      />
      <circle cx="162" cy="68" r="3" fill={MOSS} fillOpacity=".5" />
      <text
        x="200"
        y="104"
        textAnchor="middle"
        {...mono}
        fontWeight="500"
        fontSize="12"
        letterSpacing=".6"
        fill={INK}
      >
        STM32U575
      </text>
      <text x="200" y="120" textAnchor="middle" {...mono} fontSize="8" letterSpacing=".8" fill={MOSS}>
        CORTEX-M33
      </text>
      {/* LoRa module under its shield can */}
      <rect
        x="300"
        y="44"
        width="120"
        height="122"
        rx="8"
        fill="#1B2B24"
        stroke={MOSS}
        strokeOpacity=".6"
        strokeWidth="1.5"
      />
      <path
        d="M310 54 L410 156 M330 54 L410 136 M310 74 L390 156"
        stroke={MOSS}
        strokeOpacity=".12"
        strokeWidth="10"
      />
      <text
        x="360"
        y="104"
        textAnchor="middle"
        {...mono}
        fontWeight="500"
        fontSize="11"
        letterSpacing="1"
        fill={INK}
      >
        LoRa
      </text>
      <text x="360" y="120" textAnchor="middle" {...mono} fontSize="8" letterSpacing=".8" fill={MOSS}>
        RADIO · SPI
      </text>
      {/* antenna feed, matching network and meander antenna */}
      <rect x="430" y="141" width="14" height="14" rx="2" fill="#0D1512" stroke={MOSS} strokeOpacity=".6" />
      <path
        d={ANTENNA_TRACE}
        fill="none"
        stroke={MOSS}
        strokeOpacity=".6"
        strokeWidth="2.5"
        strokeLinejoin="round"
      />
      <text x="473" y="176" textAnchor="middle" {...mono} fontSize="9" letterSpacing=".8" fill={MOSS}>
        ANT
      </text>
      {/* SWD debug header */}
      <g id="swd">
        {swd.map((x) => (
          <circle
            key={x}
            cx={x}
            cy="188"
            r="4"
            fill="none"
            stroke={MOSS}
            strokeOpacity=".6"
            strokeWidth="1.5"
          />
        ))}
      </g>
      <text x="374" y="191" {...mono} fontSize="9" letterSpacing=".8" fill={MOSS}>
        SWD
      </text>
      <text
        x="132"
        y="34"
        fontFamily="Instrument Sans Variable, Instrument Sans, sans-serif"
        fontWeight="600"
        fontSize="13"
        fill={INK}
      >
        SerraNode
      </text>
      <text x="132" y="184" {...mono} fontWeight="500" fontSize="12" letterSpacing="1.2" fill={INK} id="tag">
        {tag}
      </text>
    </svg>
  );
}
