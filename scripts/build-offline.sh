#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESKTOP_DIR="${SCRIPT_DIR}/desktop"
REPO_ROOT="${SCRIPT_DIR}"

usage() {
  cat <<'EOF'
Build Claude Code Haha for offline distribution.

Usage:
  ./scripts/build-offline.sh [OPTIONS]

Options:
  --platform PLATFORM    Build for: windows, linux, or all (default: all)
  --skip-deps            Skip installing dependencies
  --output DIR           Output directory
  -h, --help             Show this help

Environment:
  SKIP_INSTALL=1         Skip `bun install`
  OPEN_OUTPUT=1          Open output directory after build

Examples:
  ./scripts/build-offline.sh                    # Build for all platforms
  ./scripts/build-offline.sh --platform linux   # Build for Linux only
  ./scripts/build-offline.sh --platform windows # Build for Windows only

Requirements:
  Linux:   Rust, Bun, GCC/Clang
  Windows: Visual Studio 2022 Build Tools, Rust, Bun

EOF
}

PLATFORM="all"
SKIP_DEPS=false
OUTPUT_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --platform) PLATFORM="$2"; shift 2 ;;
    --skip-deps) SKIP_DEPS=true; shift ;;
    --output) OUTPUT_DIR="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1"; usage; exit 1 ;;
  esac
done

case "${PLATFORM}" in
  linux|windows|all) ;;
  *) echo "Invalid platform: ${PLATFORM}"; usage; exit 1 ;;
esac
case "$(uname -s)" in
  Linux|Darwin|MINGW*|MSYS*) ;;
  *) echo "Unsupported OS: $(uname -s)"; exit 1 ;;
esac

if [[ "${SKIP_DEPS}" == "false" ]] && [[ "${SKIP_INSTALL:-0}" != "1" ]]; then
  echo "=========================================="
  echo "Installing dependencies..."
  echo "=========================================="

  echo "Installing root dependencies..."
  (cd "${REPO_ROOT}" && bun install) || { echo "Failed to install root dependencies"; exit 1; }

  echo "Installing desktop dependencies..."
  (cd "${DESKTOP_DIR}" && bun install) || { echo "Failed to install desktop dependencies"; exit 1; }

  echo "Installing adapter dependencies..."
  if [[ -d "${REPO_ROOT}/adapters" ]]; then
    (cd "${REPO_ROOT}/adapters" && bun install) || echo "Warning: adapters install failed, continuing..."
  fi
fi

build_linux() {
  echo ""
  echo "=========================================="
  echo "Building Linux package..."
  echo "=========================================="

  if [[ ! -x "${DESKTOP_DIR}/scripts/build-linux-x64.sh" ]]; then
    echo "Linux build script not found!"
    return 1
  fi

  bash "${DESKTOP_DIR}/scripts/build-linux-x64.sh" "$@"
}

build_windows() {
  echo ""
  echo "=========================================="
  echo "Building Windows package..."
  echo "=========================================="

  if [[ ! -f "${DESKTOP_DIR}/scripts/build-windows-x64.ps1" ]]; then
    echo "Windows build script not found!"
    return 1
  fi

  if [[ "$(uname -s)" == "Linux" ]] || [[ "$(uname -s)" == "Darwin" ]]; then
    echo "Windows build must be run on Windows with PowerShell"
    return 1
  fi

  powershell -ExecutionPolicy Bypass -File "${DESKTOP_DIR}/scripts/build-windows-x64.ps1" "$@"
}

echo "=========================================="
echo "Building Claude Code Haha Offline Package"
echo "Platform: ${PLATFORM}"
echo "=========================================="

case "${PLATFORM}" in
  linux)
    build_linux
    ;;
  windows)
    build_windows
    ;;
  all)
    if [[ "$(uname -s)" == "Linux" ]]; then
      build_linux
      echo ""
      echo "=========================================="
      echo "NOTE: Windows build must be run on Windows"
      echo "Copy this repo to Windows and run:"
      echo "  powershell -ExecutionPolicy Bypass -File desktop/scripts/build-windows-x64.ps1"
      echo "=========================================="
    elif [[ "$(uname -s)" == "Darwin" ]]; then
      echo "Building macOS..."
      if [[ -x "${DESKTOP_DIR}/scripts/build-macos-arm64.sh" ]]; then
        bash "${DESKTOP_DIR}/scripts/build-macos-arm64.sh"
      else
        echo "macOS build script not found!"
      fi
      echo ""
      echo "=========================================="
      echo "NOTE: Windows build must be run on Windows"
      echo "=========================================="
    else
      build_windows
      echo ""
      echo "=========================================="
      echo "NOTE: Linux build must be run on Linux"
      echo "=========================================="
    fi
    ;;
esac

echo ""
echo "=========================================="
echo "Build process completed!"
echo "=========================================="
echo "Build artifacts are in:"
echo "  ${DESKTOP_DIR}/build-artifacts/"
echo ""

if [[ "${OPEN_OUTPUT:-0}" == "1" ]]; then
  case "$(uname -s)" in
    Linux) xdg-open "${DESKTOP_DIR}/build-artifacts/" 2>/dev/null || ls -la "${DESKTOP_DIR}/build-artifacts/" ;;
    Darwin) open "${DESKTOP_DIR}/build-artifacts/" ;;
    MINGW*|MSYS*) explorer.exe "${DESKTOP_DIR}\\build-artifacts\\" ;;
  esac
fi
