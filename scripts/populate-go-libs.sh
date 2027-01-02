#!/usr/bin/env bash
# Populate bindings/go/lib/<os_arch>/libgraphdblite_ffi.a from a published release.
#
# Usage:
#   scripts/populate-go-libs.sh v0.1.0
#   scripts/populate-go-libs.sh --dry-run v0.1.0
#
# Fetches the four FFI archives from the tag's GitHub release and extracts each
# libgraphdblite_ffi.a into bindings/go/lib/<os_arch>/. Stages the results
# with `git add -f` so they can be committed.
#
# GitHub settings — defaults to ds7n/graphdblite; override with:
#   GITHUB_OWNER=your-org    GITHUB_REPO=graphdblite
# --github is accepted and does nothing: release-go.yml passes it, also for older tags
# whose copy of this script needs it.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LIB_DIR="$REPO_ROOT/bindings/go/lib"

# GitHub settings — override via env.
GITHUB_OWNER="${GITHUB_OWNER:-ds7n}"
GITHUB_REPO="${GITHUB_REPO:-graphdblite}"

DRY_RUN=false
TAG=""

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[0;33m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'
log()  { echo -e "${CYAN}==> ${NC}${BOLD}$*${NC}"; }
ok()   { echo -e "  ${GREEN}✓${NC} $*"; }
warn() { echo -e "  ${YELLOW}!${NC} $*"; }
err()  { echo -e "  ${RED}✗${NC} $*" >&2; }

print_help() {
  sed -n '2,/^set -/{ /^#/s/^# \?//p }' "$0"
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) print_help ;;
    --github)  ;;
    --dry-run) DRY_RUN=true ;;
    v*)        TAG="$1" ;;
    *)         err "Unknown arg: $1"; exit 1 ;;
  esac
  shift
done

if [[ -z "$TAG" ]]; then
  err "Missing release tag (e.g. v0.1.0)"
  exit 1
fi

# triple -> os_arch directory under bindings/go/lib
declare -A TRIPLES=(
  [x86_64-unknown-linux-gnu]="linux_amd64"
  [aarch64-unknown-linux-gnu]="linux_arm64"
  [aarch64-apple-darwin]="darwin_arm64"
  [x86_64-pc-windows-gnu]="windows_amd64"
)

# windows-gnu is packaged as .zip by .github/workflows/dev-build.yml; the
# unix triples are .tar.gz.
archive_ext() {
  case "$1" in
    *windows-gnu) echo "zip" ;;
    *)            echo "tar.gz" ;;
  esac
}

asset_url() {
  echo "https://github.com/$GITHUB_OWNER/$GITHUB_REPO/releases/download/$TAG/$1"
}

run() {
  if $DRY_RUN; then
    echo -e "  ${YELLOW}[dry-run]${NC} $*"
  else
    "$@"
  fi
}

log "Populating Go FFI libs from GitHub release $TAG"

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

populated=()
for triple in "${!TRIPLES[@]}"; do
  os_arch="${TRIPLES[$triple]}"
  ext=$(archive_ext "$triple")
  filename="graphdblite-ffi-${triple}.${ext}"
  url=$(asset_url "$filename")
  dest_dir="$LIB_DIR/$os_arch"
  dest_lib="$dest_dir/libgraphdblite_ffi.a"

  log "  $triple -> $os_arch"
  if [[ ! -d "$dest_dir" ]]; then
    err "Missing destination dir $dest_dir (per-platform layout)"
    exit 1
  fi

  archive="$WORK_DIR/$filename"
  if $DRY_RUN; then
    echo -e "    ${YELLOW}[dry-run]${NC} curl -fL $url -o $archive"
  else
    if ! curl -fL --progress-bar "$url" -o "$archive"; then
      err "Download failed: $url"
      exit 1
    fi
  fi

  extract_dir="$WORK_DIR/$triple"
  mkdir -p "$extract_dir"
  if ! $DRY_RUN; then
    case "$ext" in
      tar.gz) tar xzf "$archive" -C "$extract_dir" ;;
      zip)    unzip -q "$archive" -d "$extract_dir" ;;
    esac
    src_lib="$extract_dir/libgraphdblite_ffi.a"
    if [[ ! -f "$src_lib" ]]; then
      err "libgraphdblite_ffi.a not found in $filename"
      exit 1
    fi
    cp "$src_lib" "$dest_lib"
    ok "$(du -h "$dest_lib" | cut -f1)  $dest_lib"
  fi
  populated+=("$dest_lib")
done

log "Staging libs with git add -f"
for lib in "${populated[@]}"; do
  run git -C "$REPO_ROOT" add -f "$lib"
done

echo
log "Next steps"
echo "  git -C \"$REPO_ROOT\" status"
echo "  git -C \"$REPO_ROOT\" commit -m \"release: $TAG Go FFI libs\""
echo "  git -C \"$REPO_ROOT\" tag -a \"bindings/go/$TAG\" -m \"Go binding $TAG\""
echo "  git -C \"$REPO_ROOT\" push origin \"bindings/go/$TAG\""
