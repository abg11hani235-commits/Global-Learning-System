#!/usr/bin/env bash
# Non-destructive POSIX installer for Global Learning System.
# NOTE: Authored on Windows; runtime execution on macOS/Linux is UNTESTED until executed on target OS.
set -euo pipefail

DRY_RUN=0
MODE="plugin"
TARGET_DIR=""
YES=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --mode)
      [[ $# -ge 2 ]] || { echo "Missing value for --mode" >&2; exit 2; }
      MODE="$2"; shift 2 ;;
    --target-dir)
      [[ $# -ge 2 ]] || { echo "Missing value for --target-dir" >&2; exit 2; }
      TARGET_DIR="$2"; shift 2 ;;
    --yes) YES=1; shift ;;
    -h|--help)
      echo "Usage: $0 [--dry-run] [--mode plugin|skills-only] [--target-dir PATH] [--yes]"
      exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

if [[ "$MODE" != "plugin" && "$MODE" != "skills-only" ]]; then
  echo "Invalid --mode '$MODE' (expected plugin or skills-only)" >&2
  exit 2
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
PROTECTED_FILES=("learning_index.md" "learning_history.md" "project_profiles.md")

if [[ -z "$TARGET_DIR" ]]; then
  if [[ -z "${HOME:-}" ]]; then
    echo "UNRESOLVED_PATH: HOME is unset" >&2
    exit 2
  fi
  TARGET_DIR="$HOME/.gemini/config"
fi

case "$TARGET_DIR" in
  "/"|"\\") echo "Unsafe target directory rejected: $TARGET_DIR" >&2; exit 2 ;;
esac
if [[ "$TARGET_DIR" =~ (^|/)\.\.(/|$) ]]; then
  echo "Unsafe path traversal '..' rejected: $TARGET_DIR" >&2
  exit 2
fi
if [[ -L "$TARGET_DIR" ]]; then
  echo "Unsafe symlink target directory rejected: $TARGET_DIR" >&2
  exit 2
fi

PYTHON_BIN="$(command -v python3 || command -v python || true)"
if [[ -z "$PYTHON_BIN" ]]; then
  echo "Python interpreter not found to run validate_package.py" >&2
  exit 2
fi

echo "[PRE-FLIGHT] Validating source package..."
"$PYTHON_BIN" "$REPO_ROOT/scripts/validate_package.py" --root "$REPO_ROOT"

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    "$PYTHON_BIN" -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$1"
  fi
}

is_protected() {
  local fname="$1"
  for p in "${PROTECTED_FILES[@]}"; do
    [[ "$fname" == "$p" ]] && return 0
  done
  return 1
}

CREATED_FILES=()
BACKUP_DESTS=()
BACKUP_SRCS=()

process_file() {
  local src="$1"
  local dest="$2"
  local fname
  fname="$(basename "$src")"
  local src_hash
  src_hash="$(sha256_file "$src")"

  if [[ ! -e "$dest" ]]; then
    if [[ $DRY_RUN -eq 1 ]]; then
      echo "[DRY-RUN][NEW] $dest"
    else
      mkdir -p "$(dirname "$dest")"
      cp "$src" "$dest"
      [[ "$(sha256_file "$dest")" == "$src_hash" ]] || { echo "Hash verification failed: $dest" >&2; exit 1; }
      echo "[CREATED] $dest"
      CREATED_FILES+=("$dest")
    fi
    return 0
  fi

  if [[ -L "$dest" ]]; then
    echo "Unsafe symlink destination rejected: $dest" >&2
    exit 1
  fi

  local existing_hash
  existing_hash="$(sha256_file "$dest")"
  if [[ "$existing_hash" == "$src_hash" ]]; then
    echo "[IDENTICAL][SKIP] $dest"
    return 0
  fi

  if is_protected "$fname"; then
    echo "[PROTECTED][PRESERVED] $dest differs; preserved byte-for-byte. Merge manually from: $src"
    return 0
  fi

  local approved=0
  if [[ $YES -eq 1 ]]; then
    approved=1
  elif [[ $DRY_RUN -eq 1 ]]; then
    echo "[DRY-RUN][MODIFIED] Would prompt before backup (.bak.$TIMESTAMP) and replace: $dest"
    return 0
  else
    read -r -p "Modified file exists at '$dest'. Back up and replace? [y/N] " reply
    [[ "$reply" =~ ^[Yy]$ ]] && approved=1
  fi

  if [[ $approved -eq 0 ]]; then
    echo "[SKIPPED] $dest"
    return 0
  fi

  local backup_path="${dest}.bak.${TIMESTAMP}"
  if [[ $DRY_RUN -eq 1 ]]; then
    echo "[DRY-RUN][BACKUP+REPLACE] $dest -> $backup_path"
    return 0
  fi

  cp "$dest" "$backup_path"
  [[ -f "$backup_path" && "$(sha256_file "$backup_path")" == "$existing_hash" ]] || {
    echo "Backup verification failed for '$backup_path'. Aborting." >&2
    exit 1
  }
  cp "$src" "$dest"
  [[ "$(sha256_file "$dest")" == "$src_hash" ]] || {
    echo "Post-copy hash mismatch for '$dest'. Backup kept at '$backup_path'." >&2
    exit 1
  }
  echo "[UPDATED] $dest (backup: $backup_path)"
  BACKUP_DESTS+=("$dest")
  BACKUP_SRCS+=("$backup_path")
}

map_tree() {
  local src_base="$1"
  local dest_base="$2"
  while IFS= read -r -d '' f; do
    local rel="${f#"$src_base"/}"
    process_file "$f" "$dest_base/$rel"
  done < <(find "$src_base" -type f -print0 | sort -z)
}

if [[ "$MODE" == "plugin" ]]; then
  map_tree "$REPO_ROOT/plugins/continuous-learning" "$TARGET_DIR/plugins/continuous-learning"
  map_tree "$REPO_ROOT/plugins/engineering-guardrails" "$TARGET_DIR/plugins/engineering-guardrails"
  map_tree "$REPO_ROOT/skills" "$TARGET_DIR/skills"
else
  map_tree "$REPO_ROOT/skills" "$TARGET_DIR/skills"
  map_tree "$REPO_ROOT/plugins/continuous-learning/skills/continuous-learning" "$TARGET_DIR/skills/continuous-learning"
fi

if [[ $DRY_RUN -eq 0 ]]; then
  echo ""
  echo "=== Rollback Instructions (Current Run Only) ==="
  for i in "${!BACKUP_DESTS[@]}"; do
    echo "cp '${BACKUP_SRCS[$i]}' '${BACKUP_DESTS[$i]}'"
  done
  for cf in "${CREATED_FILES[@]}"; do
    echo "rm -f '$cf'"
  done
fi
