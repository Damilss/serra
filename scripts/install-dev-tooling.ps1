#
# SPDX-License-Identifier: LicenseRef-Serra-Proprietary
# Copyright (c) 2026 The Serra Authors. All rights reserved.
#
# File: scripts/install-dev-tooling.ps1
# Date: 2026-12-02
#
# Windows version of scripts/install-dev-tooling.sh. Installs the basic tooling
# every Serra contributor needs, whatever part they work on (CONTRIBUTING.md,
# "Getting set up > Everyone"):
#   - Git           Git for Windows
#   - Git LFS       hardware binaries and reference PDFs are stored in LFS
#                   (.gitattributes). Git for Windows bundles it. Also turns LFS
#                   on for your user and for this clone, and downloads any LFS
#                   files the clone is missing
#   - clang-format  formats C and C++ (.clang-format), from LLVM. LLVM's
#                   installer doesn't add itself to PATH, so this script adds
#                   its bin folder to your user PATH
#
# Part-specific toolchains are separate: app/README.md for app/ on Windows, and
# the folder READMEs for the rest.
#
# Needs winget (App Installer), which ships with Windows 10 1809+ and 11.
# Works in Windows PowerShell 5.1 and PowerShell 7.
#
# Safe to re-run: tools that are already installed are skipped.
#
# Usage (from the repo root; -ExecutionPolicy Bypass because local scripts are
# blocked by default):
#   powershell -ExecutionPolicy Bypass -File scripts\install-dev-tooling.ps1
#   powershell -ExecutionPolicy Bypass -File scripts\install-dev-tooling.ps1 -DryRun

[CmdletBinding()]
param(
    # Print what would run, change nothing. $env:DRY_RUN = '1' does the same.
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:DRY_RUN -eq '1') { $DryRun = $true }

$RepoRoot = Split-Path -Parent $PSScriptRoot
$LlvmBin = Join-Path $env:ProgramFiles 'LLVM\bin'

# ---- output helpers ----------------------------------------------------------

function Write-Notice([string]$Message) { Write-Host "NOTICE: $Message" }
function Write-Warn([string]$Message) { Write-Host "WARN: $Message" -ForegroundColor Yellow }
function Stop-WithError([string]$Message) {
    Write-Host "ERROR: $Message" -ForegroundColor Red
    exit 1
}

# Run a native command, or only print it in dry-run mode. Fails on a non-zero
# exit code (native commands don't throw on their own).
function Invoke-Step([string]$Command, [string[]]$Arguments = @()) {
    if ($DryRun) {
        Write-Host "+ $Command $($Arguments -join ' ')"
        return
    }
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) {
        Stop-WithError "'$Command $($Arguments -join ' ')' failed (exit code $LASTEXITCODE)"
    }
}

function Test-Command([string]$Name) {
    [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

# True if a native command exits 0. Its output is discarded. Windows PowerShell
# 5.1 turns redirected stderr into a terminating error under 'Stop', so the
# check runs under 'Continue'.
function Test-NativeSuccess([scriptblock]$Command) {
    $saved = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $Command *> $null
        $LASTEXITCODE -eq 0
    } finally {
        $ErrorActionPreference = $saved
    }
}

function Test-GitLfs {
    (Test-Command git) -and (Test-NativeSuccess { git lfs version })
}

# Reload PATH from the registry, so tools winget just installed are found
# without opening a new terminal.
function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
}

# ---- installs ----------------------------------------------------------------

function Install-WingetPackage([string]$Id, [string]$Label) {
    Write-Notice "installing $Label (winget $Id)"
    Invoke-Step winget @('install', '--exact', '--id', $Id, '--source', 'winget',
        '--accept-package-agreements', '--accept-source-agreements')
    if (-not $DryRun) { Update-SessionPath }
}

# Adds LLVM's bin folder to the user PATH, for this session and new terminals.
function Add-LlvmToPath {
    if (-not (Test-Path (Join-Path $LlvmBin 'clang-format.exe'))) { return }
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    # @() keeps this an array even when the PATH has a single entry; a bare
    # string would make `$entries + $LlvmBin` concatenate without a ';'.
    $entries = @()
    if ($user) { $entries = @($user -split ';' | Where-Object { $_ }) }
    if ($entries -notcontains $LlvmBin) {
        Write-Notice "adding $LlvmBin to your user PATH"
        if ($DryRun) {
            Write-Host "+ [Environment]::SetEnvironmentVariable('Path', <user PATH>;$LlvmBin, 'User')"
            return
        }
        [Environment]::SetEnvironmentVariable('Path', (($entries + $LlvmBin) -join ';'), 'User')
    }
    if (-not $DryRun) { Update-SessionPath }
}

function Install-Tools {
    if (-not (Test-Command winget)) {
        Stop-WithError 'winget is missing: install "App Installer" from the Microsoft Store, then re-run'
    }

    if (Test-Command git) {
        Write-Notice 'Git is installed'
    } else {
        Install-WingetPackage 'Git.Git' 'Git for Windows (includes Git LFS)'
    }

    if (Test-GitLfs) {
        Write-Notice 'Git LFS is installed'
    } else {
        Install-WingetPackage 'GitHub.GitLFS' 'Git LFS'
    }

    if (-not (Test-Command clang-format)) { Add-LlvmToPath }
    if (Test-Command clang-format) {
        Write-Notice 'clang-format is installed'
    } else {
        Install-WingetPackage 'LLVM.LLVM' 'LLVM (clang-format)'
        Add-LlvmToPath
    }
}

# ---- Git LFS setup -----------------------------------------------------------

# Turns LFS on for your user (the clean/smudge filters in ~/.gitconfig) and for
# this clone (the hooks that upload LFS files on push), then downloads any LFS
# files that were cloned as pointers before LFS was installed.
function Initialize-GitLfs {
    Write-Notice "turning on Git LFS for $env:USERNAME"
    Invoke-Step git @('lfs', 'install', '--skip-repo')

    if (-not (Test-NativeSuccess { git -C $RepoRoot rev-parse --git-dir })) {
        Write-Warn "$RepoRoot is not a git clone; skipping the per-repo LFS setup"
        return
    }

    # With core.hooksPath set (the app's husky hooks), `git lfs install` would
    # write into that folder; the hooks there have to call git lfs themselves.
    $hooks = git -C $RepoRoot config core.hooksPath
    Push-Location $RepoRoot
    try {
        if (-not $hooks) {
            Write-Notice 'installing the Git LFS hooks in this clone'
            Invoke-Step git @('lfs', 'install', '--local')
        } else {
            Write-Warn "core.hooksPath is ${hooks}: leaving the LFS hooks to it."
            Write-Warn "its pre-push hook must run 'git lfs pre-push `"`$@`"', or LFS files won't be uploaded"
        }

        Write-Notice 'downloading LFS files this clone is missing'
        Invoke-Step git @('lfs', 'pull')
    } finally {
        Pop-Location
    }
}

# ---- main --------------------------------------------------------------------

if ($DryRun) { Write-Notice 'dry run: nothing will be installed' }

Install-Tools

if (-not $DryRun) {
    if (-not (Test-GitLfs)) { Stop-WithError 'git-lfs is still missing; open a new terminal and re-run' }
}
Initialize-GitLfs

if ($DryRun) { exit 0 }

Write-Host ''
Write-Notice 'installed tools:'
$missing = $false
foreach ($tool in @('git', 'git-lfs', 'clang-format')) {
    $cmd = Get-Command $tool -ErrorAction SilentlyContinue
    if ($cmd) {
        Write-Host ('  {0,-18} {1}' -f $tool, $cmd.Source)
    } else {
        Write-Host ('  {0,-18} MISSING' -f $tool)
        $missing = $true
    }
}

Write-Host ''
Write-Host "  $(git --version)"
Write-Host "  $(git lfs version)"
if (Test-Command clang-format) { Write-Host "  $(clang-format --version)" }

if ($missing) { Stop-WithError 'some tools are missing, see above' }

# LLVM's git-clang-format is a Python script, so `git clang-format` needs Python.
if (-not ((Test-Command py) -or (Test-Command python3) -or (Test-Command python))) {
    Write-Host ''
    Write-Warn "'git clang-format' needs Python (winget install -e --id Python.Python.3.13);"
    Write-Warn "'clang-format -i <file>' works without it"
}

Write-Host ''
Write-Notice 'done. Open a new terminal so PATH changes apply everywhere.'
Write-Notice 'Toolchains for each part: app/README.md (app/ on Windows), and the'
Write-Notice 'READMEs in firmware/, model/ and base-station/.'
