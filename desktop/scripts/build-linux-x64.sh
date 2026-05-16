#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESKTOP_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${DESKTOP_DIR}/.." && pwd)"

TARGET_TRIPLE="x86_64-unknown-linux-gnu"
TAURI_TARGET_DIR="${DESKTOP_DIR}/src-tauri/target"
CANONICAL_OUTPUT_DIR="${DESKTOP_DIR}/build-artifacts/linux-x64"

usage() {
  cat <<'EOF'
Build Claude Code Haha desktop for Linux x86_64 and output an AppImage.

Usage:
  ./desktop/scripts/build-linux-x64.sh [extra tauri build args...]

Environment:
  SKIP_INSTALL=1   Skip `bun install` in the repo root and desktop app.
  OPEN_OUTPUT=1    Open the canonical artifact output directory after a successful build.
  PRESERVE_TAURI_TARGET=1
                  Keep Tauri/Rust target cache for a faster incremental build.

Examples:
  ./desktop/scripts/build-linux-x64.sh
  SKIP_INSTALL=1 ./desktop/scripts/build-linux-x64.sh
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "[build-linux-x64] This script must run on Linux." >&2
  exit 1
fi

for command in bun cargo rustc; do
  if ! command -v "${command}" >/dev/null 2>&1; then
    echo "[build-linux-x64] Missing required command: ${command}" >&2
    exit 1
  fi
done

if [[ "${SKIP_INSTALL:-0}" != "1" ]]; then
  echo "[build-linux-x64] Installing root dependencies..."
  (cd "${REPO_ROOT}" && bun install)

  echo "[build-linux-x64] Installing desktop dependencies..."
  (cd "${DESKTOP_DIR}" && bun install)
fi

echo "[build-linux-x64] Cleaning stale sidecar binaries, frontend output, and Tauri bundle cache..."
rm -rf "${DESKTOP_DIR}/src-tauri/binaries/claude-sidecar-"*
rm -rf "${DESKTOP_DIR}/dist"
rm -f "${DESKTOP_DIR}/tsconfig.tsbuildinfo"

if [[ "${PRESERVE_TAURI_TARGET:-0}" == "1" ]]; then
  echo "[build-linux-x64] PRESERVE_TAURI_TARGET=1: keeping Rust dependency cache, clearing app-specific artifacts only..."
  rm -rf "${DESKTOP_DIR}/src-tauri/target/${TARGET_TRIPLE}/release/bundle"
  rm -rf "${DESKTOP_DIR}/src-tauri/target/release/bundle"
  rm -f "${DESKTOP_DIR}/src-tauri/target/${TARGET_TRIPLE}/release/claude-code-desktop"
  rm -f "${DESKTOP_DIR}/src-tauri/target/release/claude-code-desktop"
else
  echo "[build-linux-x64] Removing Tauri target cache for ${TARGET_TRIPLE} to force fresh embedded frontend assets..."
  rm -rf "${DESKTOP_DIR}/src-tauri/target/${TARGET_TRIPLE}"
  rm -rf "${DESKTOP_DIR}/src-tauri/target/release/bundle"
  rm -f "${DESKTOP_DIR}/src-tauri/target/release/claude-code-desktop"
fi

echo "[build-linux-x64] Rebuilding frontend (tsc + vite)..."
(cd "${DESKTOP_DIR}" && bun run build)

echo "[build-linux-x64] Rebuilding sidecar for ${TARGET_TRIPLE}..."
(cd "${DESKTOP_DIR}" && TAURI_ENV_TARGET_TRIPLE="${TARGET_TRIPLE}" bun run build:sidecars)

TAURI_ARGS=(
  bunx
  tauri
  build
  --target
  "${TARGET_TRIPLE}"
  --bundles
  appimage
  --ci
  --config
  '{"build":{"beforeBuildCommand":"true"}}'
)

if [[ "$#" -gt 0 ]]; then
  TAURI_ARGS+=("$@")
fi

echo "[build-linux-x64] Building AppImage for ${TARGET_TRIPLE}..."
(
  cd "${DESKTOP_DIR}"
  export TAURI_ENV_TARGET_TRIPLE="${TARGET_TRIPLE}"
  "${TAURI_ARGS[@]}"
)

TARGETED_APPIMAGE_DIR="${TAURI_TARGET_DIR}/${TARGET_TRIPLE}/release/bundle/appimage"
FALLBACK_APPIMAGE_DIR="${TAURI_TARGET_DIR}/release/bundle/appimage"

mkdir -p "${CANONICAL_OUTPUT_DIR}"
find "${CANONICAL_OUTPUT_DIR}" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null || true

find_latest_file() {
  local search_dir="$1"
  local pattern="$2"
  if [[ -d "${search_dir}" ]]; then
    find "${search_dir}" -maxdepth 1 -type f -name "${pattern}" | sort | tail -n 1
  fi
}

LATEST_APPIMAGE="$(find_latest_file "${TARGETED_APPIMAGE_DIR}" '*.AppImage')"
if [[ -z "${LATEST_APPIMAGE}" ]]; then
  LATEST_APPIMAGE="$(find_latest_file "${FALLBACK_APPIMAGE_DIR}" '*.AppImage')"
fi

if [[ -n "${LATEST_APPIMAGE}" ]]; then
  echo "[build-linux-x64] Copying AppImage to canonical output..."
  cp -f "${LATEST_APPIMAGE}" "${CANONICAL_OUTPUT_DIR}/"
  chmod +x "${CANONICAL_OUTPUT_DIR}/$(basename "${LATEST_APPIMAGE}")"
fi

APP_VERSION=$(grep '"version"' "${DESKTOP_DIR}/src-tauri/Cargo.toml" | head -1 | sed 's/.*"\(.*\)".*/\1/')
if [[ -z "${APP_VERSION}" ]]; then
  APP_VERSION="0.2.7"
fi

cat > "${CANONICAL_OUTPUT_DIR}/BUILD_INFO.txt" <<EOF
Target triple: ${TARGET_TRIPLE}
App version: ${APP_VERSION}
Canonical output: ${CANONICAL_OUTPUT_DIR}
Canonical AppImage: ${CANONICAL_OUTPUT_DIR}/*.AppImage
Tauri AppImage output: ${LATEST_APPIMAGE:-not found}
Built at: $(date '+%Y-%m-%d %H:%M:%S %z')
EOF

echo
echo "[build-linux-x64] Build finished."
if [[ -n "${LATEST_APPIMAGE}" ]]; then
  echo "[build-linux-x64] AppImage output: ${LATEST_APPIMAGE}"
else
  echo "[build-linux-x64] No AppImage found in ${TARGETED_APPIMAGE_DIR} or ${FALLBACK_APPIMAGE_DIR}" >&2
fi
echo "[build-linux-x64] Canonical output: ${CANONICAL_OUTPUT_DIR}"

if [[ "${OPEN_OUTPUT:-0}" == "1" ]]; then
  xdg-open "${CANONICAL_OUTPUT_DIR}" 2>/dev/null || ls -la "${CANONICAL_OUTPUT_DIR}"
fi
