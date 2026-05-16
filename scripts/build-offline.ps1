#!/usr/bin/env pwsh

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$desktopDir = Join-Path $scriptDir 'desktop'
$repoRoot = $scriptDir

function Write-Step {
    param([string]$Message)
    Write-Host "[build-offline] $Message"
}

function Test-Command {
    param([string]$Name)
    return !!(Get-Command $Name -ErrorAction SilentlyContinue)
}

Write-Host @"
==========================================
Building Claude Code Haha Offline Package
==========================================

"@

$platform = $args[0] ?? 'all'
if ($platform -notmatch '^(windows|linux|all)$') {
    Write-Host "Invalid platform: $platform"
    Write-Host "Usage: .\scripts\build-offline.ps1 [windows|linux|all]"
    exit 1
}

if ($env:SKIP_INSTALL -ne '1') {
    Write-Step "Installing root dependencies..."
    Push-Location $repoRoot
    try {
        & bun install
        if ($LASTEXITCODE -ne 0) {
            Write-Step "Warning: root dependencies install failed"
        }
    } finally {
        Pop-Location
    }

    Write-Step "Installing desktop dependencies..."
    Push-Location $desktopDir
    try {
        & bun install
        if ($LASTEXITCODE -ne 0) {
            Write-Step "Warning: desktop dependencies install failed"
        }
    } finally {
        Pop-Location
    }

    $adaptersDir = Join-Path $repoRoot 'adapters'
    if (Test-Path (Join-Path $adaptersDir 'package.json')) {
        Write-Step "Installing adapter dependencies..."
        Push-Location $adaptersDir
        try {
            & bun install
        } finally {
            Pop-Location
        }
    }
}

switch ($platform) {
    'windows' {
        Write-Step "Building Windows package..."
        & powershell -ExecutionPolicy Bypass -File (Join-Path $desktopDir 'scripts\build-windows-x64.ps1')
    }
    'linux' {
        Write-Step "Linux build must be run on Linux with bash"
    }
    'all' {
        if ($env:OS -eq 'Windows_NT') {
            Write-Step "Building Windows package..."
            & powershell -ExecutionPolicy Bypass -File (Join-Path $desktopDir 'scripts\build-windows-x64.ps1')
            Write-Step ""
            Write-Step "=========================================="
            Write-Step "NOTE: Linux build must be run on Linux"
            Write-Step "=========================================="
        } else {
            Write-Step "Platform not supported for Windows builds"
        }
    }
}

Write-Host ""
Write-Step "Build artifacts are in:"
Write-Step "  $desktopDir\build-artifacts\"
