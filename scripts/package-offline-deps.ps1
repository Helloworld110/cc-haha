[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$RemainingArgs
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = (Resolve-Path (Join-Path $scriptDir '..')).Path
$offlineDir = Join-Path $repoRoot 'offline-packages'

function Write-Step {
    param([string]$Message)
    Write-Host "[package-offline-deps] $Message"
}

function Get-CacheSize {
    param([string]$Path)
    if (Test-Path $Path) {
        $size = (Get-ChildItem -Path $Path -Recurse -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
        if ($null -eq $size) { $size = 0 }
        return $size
    }
    return 0
}

Write-Step "Creating offline package directory..."
New-Item -ItemType Directory -Force -Path $offlineDir | Out-Null

Write-Step "Finding Bun cache..."
$bunCachePaths = @(
    "$env:USERPROFILE\.bun\install\cache",
    "$env:LOCALAPPDATA\bun\cache",
    "$env:APPDATA\bun\cache"
)

$foundCache = $null
foreach ($path in $bunCachePaths) {
    if (Test-Path $path) {
        $foundCache = $path
        break
    }
}

if ($foundCache) {
    Write-Step "Found Bun cache at: $foundCache"
    $cacheSize = Get-CacheSize -Path $foundCache
    Write-Step "Cache size: $([math]::Round($cacheSize / 1MB, 2)) MB"

    $cacheArchive = Join-Path $offlineDir 'node-cache.tar.gz'
    Write-Step "Archiving Bun cache..."

    try {
        tar -czf $cacheArchive -C (Split-Path $foundCache) -p (Split-Path $foundCache -Leaf)
        if ((Test-Path $cacheArchive) -and ((Get-Item $cacheArchive).Length -gt 0)) {
            Write-Step "Bun cache archived to: $cacheArchive"
        } else {
            Write-Step "Cache archive empty, skipping"
            Remove-Item -LiteralPath $cacheArchive -Force -ErrorAction SilentlyContinue
        }
    } catch {
        Write-Step "Warning: Failed to archive cache: $_"
    }
} else {
    Write-Step "No Bun cache found, skipping"
}

Write-Step "Creating dependency manifest..."

$manifestContent = @"
# Offline Dependencies

This directory contains cached dependencies for offline installation.

## Contents

### node-cache.tar.gz (optional)
Pre-cached npm/bun packages. Extract to:
- Windows: %USERPROFILE%\\.bun\\install\\cache and %USERPROFILE%\\.npm
- Linux/macOS: ~/.bun/install/cache and ~/.npm

## Installation Instructions

### Windows (PowerShell)
\`\`\`powershell
# Extract bun cache
tar -xzf node-cache.tar.gz -C $env:USERPROFILE

# Install project dependencies
bun install --offline
\`\`\`

### Linux/macOS
\`\`\`bash
tar -xzf node-cache.tar.gz -C ~/
bun install --offline
\`\`\`

## Prerequisites

Before offline install, ensure these tools are installed:

### Windows
- Visual Studio 2022 Build Tools with C++ workload
- Rust (https://rustup.rs)
- Bun (https://bun.sh)

### Linux
- GCC/Clang for native dependencies
- Rust (https://rustup.rs)
- Bun (https://bun.sh)

### macOS
- Xcode Command Line Tools
- Rust (https://rustup.rs)
"@

$manifestPath = Join-Path $offlineDir 'DEPENDENCIES.md'
Set-Content -Path $manifestPath -Value $manifestContent -Encoding UTF8

Write-Step "Creating installation script..."

$installScriptContent = @'
@echo off
setlocal enabledelayedexpansion

echo [install-deps] Extracting node cache...
if exist "%~dp0node-cache.tar.gz" (
    tar -xzf "%~dp0node-cache.tar.gz" -C "%USERPROFILE%"
    echo [install-deps] Cache extracted successfully
) else (
    echo [install-deps] No cache archive found, skipping
)

echo [install-deps] Installing project dependencies...
cd /d "%~dp0.."
bun install --offline || bun install
echo [install-deps] Dependencies installed
pause
'@

$installScriptPath = Join-Path $offlineDir 'install-deps.bat'
Set-Content -Path $installScriptPath -Value $installScriptContent -Encoding ASCII

Write-Step "Creating offline package tarball..."
$archiveName = "cc-haha-offline-$(Get-Date -Format 'yyyyMMdd').zip"
$archivePath = Join-Path $repoRoot $archiveName

if (Test-Path $archivePath) {
    Remove-Item -LiteralPath $archivePath -Force
}

Compress-Archive -Path "$offlineDir\*" -DestinationPath $archivePath -CompressionLevel Optimal

Write-Step "Done!"
Write-Step "Offline package created: $archivePath"
Write-Step "Offline packages directory: $offlineDir"
