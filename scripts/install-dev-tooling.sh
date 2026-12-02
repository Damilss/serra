#!/usr/bin/env bash
#
# SPDX-License-Identifier: LicenseRef-Serra-Proprietary
# Copyright (c) 2026 The Serra Authors. All rights reserved.
#
# File: scripts/install-dev-tooling.sh
# Date: 2026-12-02
#
# Installs the basic tooling every Serra contributor needs, whatever part they
# work on (CONTRIBUTING.md, "Getting set up > Everyone"):
#   - Git
#   - Git LFS       hardware binaries and reference PDFs are stored in LFS
#                   (.gitattributes). Also turns LFS on for your user and for
#                   this clone, and downloads any LFS files the clone is missing
#   - clang-format  formats C and C++ (.clang-format); brings `git clang-format`
#
# Part-specific toolchains are separate: scripts/install-app-tooling.sh for
# app/, and the folder READMEs for the rest.
#
# Supported:
#   - Debian-based Linux with apt: Ubuntu, Debian, Raspberry Pi OS
#   - macOS with Homebrew (installed if missing)
# Windows: scripts/install-dev-tooling.ps1
#
# Safe to re-run: tools that are already installed are skipped.
#
# Usage:
#   scripts/install-dev-tooling.sh
#   DRY_RUN=1 scripts/install-dev-tooling.sh   # print what would run, change nothing

set -euo pipefail

DRY_RUN="${DRY_RUN:-0}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ---- output helpers ----------------------------------------------------------

notice() { echo "NOTICE: $*"; }
warn() { echo "WARN: $*" >&2; }
die() {
	echo "ERROR: $*" >&2
	exit 1
}

# Run a command, or only print it in dry-run mode.
run() {
	if [[ "$DRY_RUN" == 1 ]]; then
		echo "+ $*"
	else
		"$@"
	fi
}

have() { command -v "$1" >/dev/null 2>&1; }

git_lfs_ok() { have git && git lfs version >/dev/null 2>&1; }

# ---- Linux (apt) -------------------------------------------------------------

install_linux() {
	have apt-get || die "this script only supports apt-based Linux (Ubuntu, Debian, Raspberry Pi OS); install git, git-lfs and clang-format with your package manager"

	# Debian's clang-format package also installs git-clang-format.
	local pkgs=()
	have git || pkgs+=(git)
	git_lfs_ok || pkgs+=(git-lfs)
	have clang-format || pkgs+=(clang-format)

	if [[ "${#pkgs[@]}" == 0 ]]; then
		notice "git, git-lfs and clang-format are installed"
		return
	fi
	notice "installing ${pkgs[*]} with apt"
	run sudo apt-get update
	run sudo apt-get install -y "${pkgs[@]}"
	hash -r
}

# ---- macOS (Homebrew) --------------------------------------------------------

install_homebrew() {
	notice "installing Homebrew (official installer, will ask for your password)"
	if [[ "$DRY_RUN" == 1 ]]; then
		echo "+ /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
		return
	fi
	/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" ||
		die "Homebrew install failed"

	# Put brew on PATH for the rest of this script.
	local prefix
	for prefix in /opt/homebrew /usr/local; do
		if [[ -x "$prefix/bin/brew" ]]; then
			eval "$("$prefix/bin/brew" shellenv)"
			break
		fi
	done
	have brew || die "Homebrew installed but brew is not on PATH; open a new terminal and re-run"
}

install_macos() {
	if have brew; then
		notice "Homebrew is installed"
	else
		install_homebrew
	fi

	# The Xcode command line tools provide git.
	if ! xcode-select -p >/dev/null 2>&1; then
		notice "Xcode command line tools missing: installing (a dialog will open)"
		run xcode-select --install || true
		die "re-run this script once the Xcode command line tools finish installing"
	fi

	# Homebrew's clang-format formula also installs git-clang-format.
	local formulas=()
	git_lfs_ok || formulas+=(git-lfs)
	have clang-format || formulas+=(clang-format)

	if [[ "${#formulas[@]}" == 0 ]]; then
		notice "git-lfs and clang-format are installed"
		return
	fi
	notice "installing ${formulas[*]} with Homebrew"
	run brew install "${formulas[@]}"
	hash -r
}

# ---- Git LFS setup (both OSes) -----------------------------------------------

# Turns LFS on for your user (the clean/smudge filters in ~/.gitconfig) and for
# this clone (the hooks that upload LFS files on push), then downloads any LFS
# files that were cloned as pointers before LFS was installed.
setup_git_lfs() {
	notice "turning on Git LFS for ${USER:-$(id -un)}"
	run git lfs install --skip-repo

	git -C "$REPO_ROOT" rev-parse --git-dir >/dev/null 2>&1 || {
		warn "$REPO_ROOT is not a git clone; skipping the per-repo LFS setup"
		return
	}

	# With core.hooksPath set (the app's husky hooks), `git lfs install` would
	# write into that folder; the hooks there have to call git lfs themselves.
	local hooks
	hooks="$(git -C "$REPO_ROOT" config core.hooksPath || true)"
	if [[ -z "$hooks" ]]; then
		notice "installing the Git LFS hooks in this clone"
		(cd "$REPO_ROOT" && run git lfs install --local)
	else
		warn "core.hooksPath is $hooks: leaving the LFS hooks to it."
		warn "its pre-push hook must run 'git lfs pre-push \"\$@\"', or LFS files won't be uploaded"
	fi

	notice "downloading LFS files this clone is missing"
	(cd "$REPO_ROOT" && run git lfs pull)
}

# ---- main --------------------------------------------------------------------

main() {
	local os
	os="$(uname -s)"
	notice "kernel: $os"
	[[ "$DRY_RUN" == 1 ]] && notice "dry run: nothing will be installed"

	case "$os" in
	Linux) install_linux ;;
	Darwin) install_macos ;;
	*) die "unsupported OS '$os': must be macOS or apt-based Linux (Windows: scripts/install-dev-tooling.ps1)" ;;
	esac

	if [[ "$DRY_RUN" != 1 ]]; then
		git_lfs_ok || die "git-lfs is still missing; open a new terminal and re-run"
	fi
	setup_git_lfs

	[[ "$DRY_RUN" == 1 ]] && return

	echo
	notice "installed tools:"
	local missing=0 tool
	for tool in git git-lfs clang-format git-clang-format; do
		if have "$tool"; then
			printf '  %-18s %s\n' "$tool" "$(command -v "$tool")"
		else
			printf '  %-18s MISSING\n' "$tool"
			missing=1
		fi
	done

	echo
	echo "  $(git --version)"
	echo "  $(git lfs version)"
	have clang-format && echo "  $(clang-format --version)"

	[[ "$missing" == 0 ]] || die "some tools are missing, see above"

	echo
	notice "done. Toolchains for each part: scripts/install-app-tooling.sh (app/),"
	notice "and the READMEs in firmware/, model/ and base-station/."
}

main "$@"
