#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OFFLINE_DIR="${REPO_ROOT}/offline-packages"

usage() {
  cat <<'EOF'
Package all dependencies for offline installation.

This script creates a tarball containing:
  - Node.js/Bun npm cache
  - System dependencies for Linux (if available)

Usage:
  ./scripts/package-offline-deps.sh [options]

Options:
  --no-npm-cache    Skip bundling npm cache
  --output DIR      Output directory (default: ./offline-packages)
  -h, --help        Show this help

Examples:
  ./scripts/package-offline-deps.sh
  ./scripts/package-offline-deps.sh --output /path/to/offline
EOF
}

SKIP_NPM_CACHE=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-npm-cache) SKIP_NPM_CACHE=true; shift ;;
    --output) OFFLINE_DIR="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1"; usage; exit 1 ;;
  esac
done

echo "[package-offline-deps] Creating offline package directory..."
mkdir -p "${OFFLINE_DIR}"

if [[ "${SKIP_NPM_CACHE}" == "false" ]]; then
  echo "[package-offline-deps] Packaging Bun/npm cache..."

  BUN_CACHE_DIR="${HOME}/.bun/install/cache"
  NPM_CACHE_DIR="${HOME}/.npm"

  CACHE_ARCHIVE="${OFFLINE_DIR}/node-cache.tar.gz"

  (
    cd "${HOME}"
    tar -czf "${CACHE_ARCHIVE}" \
      -C "${HOME}" \
      --exclude='.cache/bun' \
      --exclude='.cache/npm/*/node_modules/@microsoft' \
      --exclude='.npm/_cacache/content-v2/sha512/*/*' \
      2>/dev/null || true \
      .bun/install/cache 2>/dev/null || true \
      .npm 2>/dev/null || true \
      .cache/bun 2>/dev/null || true \
      .cache/npm 2>/dev/null || true
  )

  if [[ -f "${CACHE_ARCHIVE}" ]] && [[ -s "${CACHE_ARCHIVE}" ]]; then
    echo "[package-offline-deps] Bun/npm cache archived to: ${CACHE_ARCHIVE}"
  else
    echo "[package-offline-deps] No cache found, skipping cache archive"
    rm -f "${CACHE_ARCHIVE}"
  fi
fi

echo "[package-offline-deps] Creating dependency manifest..."

cat > "${OFFLINE_DIR}/DEPENDENCIES.md" <<'MANIFEST'
# Offline Dependencies

This directory contains cached dependencies for offline installation.

## Contents

### node-cache.tar.gz (optional)
Pre-cached npm/bun packages. Extract to:
- Linux/macOS: ~/.bun/install/cache and ~/.npm
- Windows: %USERPROFILE%\.bun\install\cache and %USERPROFILE%\.npm

## Installation Instructions

### Linux/macOS
```bash
tar -xzf node-cache.tar.gz -C ~/
```

### Windows (PowerShell)
```powershell
tar -xzf node-cache.tar.gz -C $env:USERPROFILE
```

## Prerequisites

Before offline install, ensure these tools are installed:

### Linux
- Rust (https://rustup.rs)
- Bun (https://bun.sh)
- GCC/Clang for native dependencies

### Windows
- Visual Studio 2022 Build Tools with C++ workload
- Rust (https://rustup.rs)
- Bun (https://bun.sh)

### macOS
- Xcode Command Line Tools
- Rust (https://rustup.rs)
MANIFEST

echo "[package-offline-deps] Creating installation script..."

cat > "${OFFLINE_DIR}/install-deps.sh" <<'INSTALLSCRIPT'
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[install-deps] Extracting node cache..."
if [[ -f "${SCRIPT_DIR}/node-cache.tar.gz" ]]; then
  tar -xzf "${SCRIPT_DIR}/node-cache.tar.gz" -C ~/
  echo "[install-deps] Cache extracted successfully"
else
  echo "[install-deps] No cache archive found, skipping"
fi

echo "[install-deps] Installing project dependencies..."
cd "$(dirname "${SCRIPT_DIR}")"
bun install --offline || bun install
echo "[install-deps] Dependencies installed"
INSTALLSCRIPT

chmod +x "${OFFLINE_DIR}/install-deps.sh"

echo "[package-offline-deps] Creating offline package tarball..."
cd "${REPO_ROOT}"
tar -czf "cc-haha-offline-$(date +%Y%m%d).tar.gz" offline-packages/

echo "[package-offline-deps] Done!"
echo "Offline package created: ${REPO_ROOT}/cc-haha-offline-$(date +%Y%m%d).tar.gz"
echo "Offline packages directory: ${OFFLINE_DIR}"
