#!/usr/bin/env bash
# Non-destructive POSIX installer for Global Learning System.
# Linux (WSL2 Ubuntu) runtime verified; macOS runtime remains UNTESTED.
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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
PROTECTED_FILES=("learning_index.md" "learning_history.md" "project_profiles.md")

CREATED_FILES=()
BACKUP_DESTS=()
BACKUP_SRCS=()
OP_LOG=()
INTERRUPTED=0
FAIL_REASON=""

record_op() {
  OP_LOG+=("$1")
}

add_created_file() {
  local path="$1"
  local existing
  if [[ ${#CREATED_FILES[@]} -gt 0 ]]; then
    for existing in "${CREATED_FILES[@]}"; do
      [[ "$existing" == "$path" ]] && return 0
    done
  fi
  CREATED_FILES+=("$path")
}

cleanup_staging_backup() {
  local stage_path="$1"
  local owned_by_run="${2:-0}"
  [[ "$owned_by_run" -eq 1 ]] || return 0
  if [[ ! -e "$stage_path" && ! -L "$stage_path" ]]; then
    return 0
  fi
  if [[ -L "$stage_path" || ! -f "$stage_path" ]]; then
    record_op "FAILED CLEANUP_STAGING_BACKUP (unsafe object preserved): $stage_path"
    return 1
  fi
  if ! rm -f "$stage_path" || [[ -e "$stage_path" || -L "$stage_path" ]]; then
    add_created_file "$stage_path"
    record_op "FAILED CLEANUP_STAGING_BACKUP: $stage_path"
    return 1
  fi
  record_op "CLEANED_STAGING_BACKUP: $stage_path"
  return 0
}

print_transaction_report() {
  local exit_code="$1"
  echo ""
  echo "=== Operation Summary ==="
  if [[ ${#OP_LOG[@]} -eq 0 ]]; then
    echo " - (No file operations executed)"
  else
    for entry in "${OP_LOG[@]}"; do
      echo " - $entry"
    done
  fi

  if [[ $exit_code -ne 0 || $INTERRUPTED -ne 0 ]]; then
    echo ""
    echo "=== FAILURE RECOVERY REPORT (exit=$exit_code) ==="
    [[ -n "$FAIL_REASON" ]] && echo "Failure reason: $FAIL_REASON"
  elif [[ $DRY_RUN -eq 0 ]]; then
    echo ""
    echo "=== Rollback Instructions (Current Run Only) ==="
  fi

  if [[ $DRY_RUN -eq 0 ]]; then
    if [[ ${#BACKUP_DESTS[@]} -eq 0 && ${#CREATED_FILES[@]} -eq 0 ]]; then
      echo "No files were created or replaced before exit."
    else
      echo "Run these exact commands to revert only files modified or created in this run:"
      local i q="'\\''"
      for ((i=${#BACKUP_DESTS[@]}-1; i>=0; i--)); do
        local src_esc="${BACKUP_SRCS[$i]//\'/$q}"
        local dst_esc="${BACKUP_DESTS[$i]//\'/$q}"
        echo "cp '${src_esc}' '${dst_esc}'"
      done
      for ((i=${#CREATED_FILES[@]}-1; i>=0; i--)); do
        local cf_esc="${CREATED_FILES[$i]//\'/$q}"
        echo "rm -f '${cf_esc}'"
      done
    fi
  fi
}

on_exit() {
  local rc=$?
  print_transaction_report "$rc"
}

on_signal() {
  local sig="$1"
  local code=130
  [[ "$sig" == "TERM" ]] && code=143
  INTERRUPTED=1
  FAIL_REASON="Interrupted by signal $sig"
  exit "$code"
}

trap on_exit EXIT
trap 'on_signal INT' INT
trap 'on_signal TERM' TERM

# Normalize an absolute POSIX path without GNU-only realpath/readlink -f
normalize_posix_abs() {
  local raw="$1"
  if [[ "$raw" == *$'\n'* || "$raw" == *$'\r'* ]]; then
    echo "Unsafe control character in path rejected" >&2
    return 1
  fi
  if [[ -z "$raw" || "${raw:0:1}" != "/" ]]; then
    echo "Expected absolute path, got: $raw" >&2
    return 1
  fi
  local IFS='/'
  local -a parts=()
  local -a stack=()
  read -ra parts <<< "$raw"
  local seg
  if [[ ${#parts[@]} -gt 0 ]]; then
    for seg in "${parts[@]}"; do
      [[ -z "$seg" || "$seg" == "." ]] && continue
      if [[ "$seg" == ".." ]]; then
        echo "Unsafe path traversal '..' rejected: $raw" >&2
        return 1
      fi
      stack+=("$seg")
    done
  fi
  if [[ ${#stack[@]} -eq 0 ]]; then
    echo "Unsafe filesystem root rejected: $raw" >&2
    return 1
  fi
  local out=""
  for seg in "${stack[@]}"; do
    out="${out}/${seg}"
  done
  printf '%s' "$out"
}

# Inspect every existing path component from '/' down to the given absolute path.
assert_no_symlink_chain() {
  local full_path="$1"
  local expect_dir="${2:-0}"
  local IFS='/'
  local -a parts=()
  read -ra parts <<< "${full_path#/}"
  local curr=""
  local seg
  if [[ ${#parts[@]} -gt 0 ]]; then
    for seg in "${parts[@]}"; do
      [[ -z "$seg" ]] && continue
      curr="${curr}/${seg}"
      if [[ -L "$curr" ]]; then
        FAIL_REASON="Unsafe symbolic link detected at path component: $curr"
        echo "$FAIL_REASON" >&2
        return 1
      fi
      if [[ -e "$curr" ]]; then
        if [[ ! -d "$curr" && ( "$curr" != "$full_path" || "$expect_dir" -eq 1 ) ]]; then
          FAIL_REASON="Expected directory but found non-directory: $curr"
          echo "$FAIL_REASON" >&2
          return 1
        fi
        # Verify directory metadata can be read reliably (fail closed)
        if [[ -d "$curr" ]] && ! ls -ld "$curr" >/dev/null 2>&1; then
          FAIL_REASON="Unable to inspect directory safely: $curr"
          echo "$FAIL_REASON" >&2
          return 1
        fi
      fi
    done
  fi
  # Physical path parity check on the deepest existing directory component
  local probe="$full_path"
  while [[ ! -d "$probe" && "$probe" != "/" ]]; do
    probe="$(dirname "$probe")"
  done
  if [[ -d "$probe" && "$probe" != "/" ]]; then
    local phys
    phys="$(cd "$probe" 2>/dev/null && pwd -P)" || {
      FAIL_REASON="Cannot resolve physical path for: $probe"
      echo "$FAIL_REASON" >&2
      return 1
    }
    if [[ "$phys" != "$probe" ]]; then
      FAIL_REASON="Ancestor path resolves through symlink ('$probe' -> '$phys')"
      echo "$FAIL_REASON" >&2
      return 1
    fi
  fi
  return 0
}

assert_containment() {
  local root="$1"
  local cand="$2"
  local norm_root="${root%/}"
  if [[ "$cand" != "$norm_root" && "$cand" != "$norm_root/"* ]]; then
    FAIL_REASON="Path escapes canonical target directory '$norm_root': $cand"
    echo "$FAIL_REASON" >&2
    return 1
  fi
}

mkdir_safe() {
  local target_root="$1"
  local dir_path="$2"
  assert_containment "$target_root" "$dir_path"
  assert_no_symlink_chain "$dir_path" 1

  local IFS='/'
  local -a segs=()
  read -ra segs <<< "${dir_path#/}"
  local curr=""
  local s
  if [[ ${#segs[@]} -gt 0 ]]; then
    for s in "${segs[@]}"; do
      [[ -z "$s" ]] && continue
      curr="${curr}/${s}"
      if [[ -L "$curr" ]]; then
        FAIL_REASON="Symlink appeared during directory creation: $curr"
        echo "$FAIL_REASON" >&2
        return 1
      fi
      if [[ ! -e "$curr" ]]; then
        if ! mkdir "$curr"; then
          FAIL_REASON="Failed to create directory safely: $curr"
          echo "$FAIL_REASON" >&2
          return 1
        fi
      elif [[ ! -d "$curr" ]]; then
        FAIL_REASON="Expected directory but found non-directory: $curr"
        echo "$FAIL_REASON" >&2
        return 1
      fi
    done
  fi
  assert_no_symlink_chain "$dir_path" 1
}

if [[ -z "$TARGET_DIR" ]]; then
  if [[ -z "${HOME:-}" ]]; then
    FAIL_REASON="UNRESOLVED_PATH: HOME is unset"
    echo "$FAIL_REASON" >&2
    exit 2
  fi
  TARGET_DIR="$HOME/.gemini/config"
fi

case "$TARGET_DIR" in
  "/"|"\\") FAIL_REASON="Unsafe target directory rejected: $TARGET_DIR"; echo "$FAIL_REASON" >&2; exit 2 ;;
esac

if [[ "${TARGET_DIR:0:1}" != "/" ]]; then
  if [[ "$TARGET_DIR" =~ (^|/)\.\.(/|$) ]]; then
    FAIL_REASON="Unsafe path traversal '..' rejected: $TARGET_DIR"
    echo "$FAIL_REASON" >&2
    exit 2
  fi
  TARGET_DIR="$(pwd -P)/$TARGET_DIR"
fi

if ! RESOLVED_TARGET="$(normalize_posix_abs "$TARGET_DIR")"; then
  FAIL_REASON="Invalid or unsafe target directory: $TARGET_DIR"
  exit 2
fi
assert_no_symlink_chain "$RESOLVED_TARGET" 1 || exit 2

PYTHON_BIN=""
for _py_cand in python3 python; do
  if command -v "$_py_cand" >/dev/null 2>&1; then
    if "$_py_cand" -c "import sys; assert sys.version_info >= (3, 8)" >/dev/null 2>&1; then
      PYTHON_BIN="$(command -v "$_py_cand")"
      break
    fi
  fi
done
if [[ -z "$PYTHON_BIN" ]]; then
  FAIL_REASON="Python 3.8+ interpreter not found to run validate_package.py"
  echo "$FAIL_REASON" >&2
  exit 2
fi

echo "[PRE-FLIGHT] Validating source package..."
if ! "$PYTHON_BIN" "$REPO_ROOT/scripts/validate_package.py" --root "$REPO_ROOT"; then
  FAIL_REASON="Source package validation failed. Installation aborted."
  echo "$FAIL_REASON" >&2
  exit 1
fi

sha256_file() {
  local target="$1"
  local digest=""
  if command -v sha256sum >/dev/null 2>&1; then
    digest="$(sha256sum "$target" | awk '{print $1}')"
  elif command -v shasum >/dev/null 2>&1; then
    digest="$(shasum -a 256 "$target" | awk '{print $1}')"
  else
    digest="$("$PYTHON_BIN" -c 'import hashlib,sys
with open(sys.argv[1],"rb") as f:
    print(hashlib.sha256(f.read()).hexdigest())' "$target")"
  fi
  digest="${digest#\\}"
  if [[ ! "$digest" =~ ^[0-9a-fA-F]{64}$ ]]; then
    FAIL_REASON="Failed to compute valid SHA-256 digest for: $target"
    echo "$FAIL_REASON" >&2
    return 1
  fi
  printf '%s' "$digest"
}

is_protected() {
  local fname="$1"
  local p
  for p in "${PROTECTED_FILES[@]}"; do
    [[ "$fname" == "$p" ]] && return 0
  done
  return 1
}

process_file() {
  local src="$1"
  local dest="$2"
  dest="$(normalize_posix_abs "$dest")"
  assert_containment "$RESOLVED_TARGET" "$dest"

  local dest_parent
  dest_parent="$(dirname "$dest")"
  assert_no_symlink_chain "$dest_parent" 1

  local fname
  fname="$(basename "$src")"
  local src_hash
  src_hash="$(sha256_file "$src")"

  if [[ ! -e "$dest" && ! -L "$dest" ]]; then
    if [[ $DRY_RUN -eq 1 ]]; then
      echo "[DRY-RUN][NEW] $dest"
      record_op "DRY-RUN CREATE: $dest"
    else
      mkdir_safe "$RESOLVED_TARGET" "$dest_parent"
      assert_no_symlink_chain "$dest_parent" 1
      local stage_path=""
      if ! stage_path="$(mktemp "${dest}.tmp.$$.XXXXXX")"; then
        FAIL_REASON="Failed to create exclusive staging file for: $dest"
        record_op "FAILED STAGE_CREATE: $dest"
        echo "$FAIL_REASON" >&2
        exit 1
      fi
      assert_containment "$RESOLVED_TARGET" "$stage_path"
      if [[ ! -f "$stage_path" || -L "$stage_path" || -s "$stage_path" ]]; then
        FAIL_REASON="Unsafe or non-exclusive staging path detected: $stage_path"
        record_op "FAILED STAGE_COLLISION: $stage_path"
        echo "$FAIL_REASON" >&2
        exit 1
      fi
      add_created_file "$stage_path"
      if ! cp "$src" "$stage_path"; then
        if [[ -f "$stage_path" && ! -L "$stage_path" ]]; then
          record_op "FAILED STAGE_COPY (partial artifact tracked): $stage_path"
        else
          record_op "FAILED COPY_CREATE: $dest"
        fi
        FAIL_REASON="Copy failed while creating new file: $dest"
        echo "$FAIL_REASON" >&2
        exit 1
      fi
      if [[ "$(sha256_file "$stage_path")" != "$src_hash" ]]; then
        FAIL_REASON="Hash verification failed on newly created file (staging): $stage_path"
        record_op "FAILED POST_COPY_HASH: $stage_path"
        echo "$FAIL_REASON" >&2
        exit 1
      fi
      assert_no_symlink_chain "$dest_parent" 1
      if [[ -e "$dest" || -L "$dest" ]]; then
        FAIL_REASON="Destination appeared unexpectedly before staging promotion: $dest"
        echo "$FAIL_REASON" >&2
        exit 1
      fi
      if ! mv "$stage_path" "$dest"; then
        FAIL_REASON="Failed to promote staged file '$stage_path' -> '$dest'."
        record_op "FAILED STAGE_PROMOTE: $dest"
        echo "$FAIL_REASON" >&2
        exit 1
      fi
      local idx_cf
      for ((idx_cf=0; idx_cf<${#CREATED_FILES[@]}; idx_cf++)); do
        if [[ "${CREATED_FILES[$idx_cf]}" == "$stage_path" ]]; then
          CREATED_FILES[$idx_cf]="$dest"
          break
        fi
      done
      if [[ "$(sha256_file "$dest")" != "$src_hash" ]]; then
        FAIL_REASON="Hash verification failed on newly created file: $dest"
        record_op "FAILED POST_COPY_HASH: $dest"
        echo "$FAIL_REASON" >&2
        exit 1
      fi
      echo "[CREATED] $dest"
      record_op "CREATED: $dest"
    fi
    return 0
  fi

  if [[ -L "$dest" ]]; then
    FAIL_REASON="Unsafe symlink destination rejected: $dest"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  if [[ -d "$dest" ]]; then
    FAIL_REASON="Unsafe destination rejected (directory exists where file expected): $dest"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  if [[ ! -f "$dest" ]]; then
    FAIL_REASON="Unsafe destination rejected (not a regular file): $dest"
    echo "$FAIL_REASON" >&2
    exit 1
  fi

  local existing_hash
  existing_hash="$(sha256_file "$dest")"
  if [[ "$existing_hash" == "$src_hash" ]]; then
    echo "[IDENTICAL][SKIP] $dest"
    record_op "SKIP_IDENTICAL: $dest"
    return 0
  fi

  if is_protected "$fname"; then
    echo "[PROTECTED][PRESERVED] $dest differs; preserved byte-for-byte. Merge manually from: $src"
    record_op "PROTECTED_SKIP: $dest"
    return 0
  fi

  local approved=0
  if [[ $YES -eq 1 ]]; then
    approved=1
  elif [[ $DRY_RUN -eq 1 ]]; then
    echo "[DRY-RUN][MODIFIED] Would prompt before backup (.bak.$TIMESTAMP) and replace: $dest"
    record_op "DRY-RUN PROMPT_REPLACE: $dest"
    return 0
  else
    local reply=""
    read -r -p "Modified file exists at '$dest'. Back up and replace? [y/N] " reply || reply=""
    [[ "$reply" =~ ^[Yy]$ ]] && approved=1
  fi

  if [[ $approved -eq 0 ]]; then
    echo "[SKIPPED] $dest"
    record_op "USER_SKIPPED: $dest"
    return 0
  fi

  local backup_path="${dest}.bak.${TIMESTAMP}"
  assert_containment "$RESOLVED_TARGET" "$backup_path"
  if [[ $DRY_RUN -eq 1 ]]; then
    echo "[DRY-RUN][BACKUP+REPLACE] $dest -> $backup_path"
    record_op "DRY-RUN BACKUP_AND_REPLACE: $dest"
    return 0
  fi

  if [[ -e "$backup_path" || -L "$backup_path" ]]; then
    FAIL_REASON="Backup destination already exists or is a symlink: '$backup_path'. Aborting."
    record_op "FAILED BACKUP_COLLISION: $backup_path"
    echo "$FAIL_REASON" >&2
    exit 1
  fi

  assert_no_symlink_chain "$dest_parent" 1
  local bak_stage=""
  if ! bak_stage="$(mktemp "${backup_path}.tmp.$$.XXXXXX")"; then
    FAIL_REASON="Failed to create exclusive backup staging file for '$backup_path'. Aborting."
    record_op "FAILED BACKUP_CREATE: $backup_path"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  assert_containment "$RESOLVED_TARGET" "$bak_stage"
  if [[ ! -f "$bak_stage" || -L "$bak_stage" || -s "$bak_stage" ]]; then
    FAIL_REASON="Unsafe or colliding backup staging path rejected: '$bak_stage'. Aborting."
    record_op "FAILED BACKUP_COLLISION: $bak_stage"
    echo "$FAIL_REASON" >&2
    exit 1
  fi

  local bak_stage_owned=1
  if ! cp "$dest" "$bak_stage"; then
    cleanup_staging_backup "$bak_stage" "$bak_stage_owned" || true
    FAIL_REASON="Backup creation failed for '$backup_path'. Aborting without modifying destination."
    record_op "FAILED BACKUP_CREATE: $backup_path"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  if [[ ! -f "$bak_stage" || -L "$bak_stage" ]]; then
    FAIL_REASON="Backup staging creation failed for '$bak_stage'. Aborting."
    record_op "FAILED BACKUP_CREATE: $backup_path"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  record_op "BACKUP_CREATED_UNVERIFIED: $bak_stage"
  local bak_stage_hash=""
  bak_stage_hash="$(sha256_file "$bak_stage")" || bak_stage_hash=""
  if [[ "$bak_stage_hash" != "$existing_hash" ]]; then
    cleanup_staging_backup "$bak_stage" "$bak_stage_owned" || true
    FAIL_REASON="Backup creation or hash verification failed for '$backup_path'. Aborting."
    record_op "FAILED BACKUP_VERIFY: $backup_path"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  if [[ -e "$backup_path" || -L "$backup_path" ]]; then
    cleanup_staging_backup "$bak_stage" "$bak_stage_owned" || true
    FAIL_REASON="Backup destination appeared unexpectedly: '$backup_path'. Aborting."
    record_op "FAILED BACKUP_COLLISION: $backup_path"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  if ! mv "$bak_stage" "$backup_path"; then
    cleanup_staging_backup "$bak_stage" "$bak_stage_owned" || true
    FAIL_REASON="Failed to promote verified backup '$bak_stage' -> '$backup_path'."
    record_op "FAILED BACKUP_CREATE: $backup_path"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  if [[ ! -f "$backup_path" || -L "$backup_path" || "$(sha256_file "$backup_path")" != "$existing_hash" ]]; then
    FAIL_REASON="Promoted backup verification failed for '$backup_path'. Aborting."
    record_op "FAILED BACKUP_VERIFY: $backup_path"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  BACKUP_DESTS+=("$dest")
  BACKUP_SRCS+=("$backup_path")
  record_op "BACKUP_VERIFIED: $backup_path"

  record_op "REPLACEMENT_STARTED: $dest"
  if ! cp "$src" "$dest"; then
    FAIL_REASON="Copy failed while replacing '$dest'. Backup kept at '$backup_path'."
    record_op "FAILED COPY_REPLACE: $dest (backup: $backup_path)"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  record_op "REPLACEMENT_COMPLETED: $dest"
  if [[ "$(sha256_file "$dest")" != "$src_hash" ]]; then
    FAIL_REASON="Post-copy hash mismatch for '$dest'. Backup kept at '$backup_path'."
    record_op "FAILED POST_COPY_HASH: $dest (backup: $backup_path)"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
  echo "[UPDATED] $dest (backup: $backup_path)"
  record_op "UPDATED: $dest (backup: $backup_path)"
}

map_tree() {
  local src_base="$1"
  local dest_base="$2"
  local done_seen=0
  local rec=""
  while IFS= read -r -d '' -u 3 rec; do
    if [[ "$rec" == "DONE" ]]; then
      done_seen=1
      break
    elif [[ "$rec" == ERR:* ]]; then
      FAIL_REASON="Source file enumeration failed: ${rec#ERR:}"
      echo "$FAIL_REASON" >&2
      exit 1
    elif [[ "$rec" == P:* ]]; then
      local f="${rec#P:}"
      if [[ "$f" != "$src_base/"* ]]; then
        FAIL_REASON="Enumerated path outside source base '$src_base': $f"
        echo "$FAIL_REASON" >&2
        exit 1
      fi
      local rel="${f#"$src_base"/}"
      process_file "$f" "$dest_base/$rel"
    else
      FAIL_REASON="Malformed enumeration record from source walker: $rec"
      echo "$FAIL_REASON" >&2
      exit 1
    fi
  done 3< <(
    "$PYTHON_BIN" -c '
import os, re, sys
repo_root = sys.argv[1]
base = sys.argv[2]
try:
    if not os.path.isdir(base):
        raise FileNotFoundError(f"Missing source directory: {base}")
    with open(os.path.join(repo_root, "MANIFEST.md"), encoding="utf-8") as fh:
        manifest_text = fh.read()
    rel_base = os.path.relpath(base, repo_root).replace(os.sep, "/")
    prefix = rel_base + "/"
    expected = sorted(
        m.group(1).strip().replace("\\", "/")
        for m in re.finditer(r"^\s*-\s+`([^`]+)`\s*$", manifest_text, re.M)
        if m.group(1).strip().replace("\\", "/").startswith(prefix)
    )
    if not expected:
        raise RuntimeError(f"No manifest entries found under {prefix}")
    def _on_walk_error(exc):
        raise exc
    paths = []
    for dp, dns, fns in os.walk(base, followlinks=False, onerror=_on_walk_error):
        dns.sort()
        for dn in dns:
            if os.path.islink(os.path.join(dp, dn)):
                raise RuntimeError(f"Symlink directory in source tree: {os.path.join(dp, dn)}")
        for fn in sorted(fns):
            p = os.path.join(dp, fn)
            if os.path.islink(p):
                raise RuntimeError(f"Symlink file in source tree: {p}")
            if not os.path.isfile(p):
                raise RuntimeError(f"Non-regular file in source tree: {p}")
            paths.append(p)
    paths.sort()
    actual = sorted(os.path.relpath(p, repo_root).replace(os.sep, "/") for p in paths)
    if actual != expected:
        missing = sorted(set(expected) - set(actual))
        extra = sorted(set(actual) - set(expected))
        raise RuntimeError(f"Source tree changed after preflight (missing={missing}, extra={extra})")
    for p in paths:
        sys.stdout.buffer.write(b"P:" + p.encode("utf-8", "surrogateescape") + b"\0")
    sys.stdout.buffer.write(b"DONE\0")
    sys.stdout.buffer.flush()
except Exception as exc:
    sys.stdout.buffer.write(b"ERR:" + str(exc).encode("utf-8", "replace") + b"\0")
    sys.stdout.buffer.flush()
    sys.exit(1)
' "$REPO_ROOT" "$src_base"
  )
  if [[ $done_seen -ne 1 ]]; then
    FAIL_REASON="Source enumeration terminated prematurely or produced malformed output for: $src_base"
    echo "$FAIL_REASON" >&2
    exit 1
  fi
}

if [[ "$MODE" == "plugin" ]]; then
  map_tree "$REPO_ROOT/plugins/continuous-learning" "$RESOLVED_TARGET/plugins/continuous-learning"
  map_tree "$REPO_ROOT/plugins/engineering-guardrails" "$RESOLVED_TARGET/plugins/engineering-guardrails"
  map_tree "$REPO_ROOT/skills" "$RESOLVED_TARGET/skills"
else
  map_tree "$REPO_ROOT/skills" "$RESOLVED_TARGET/skills"
  map_tree "$REPO_ROOT/plugins/continuous-learning/skills/continuous-learning" "$RESOLVED_TARGET/skills/continuous-learning"
fi
