#!/usr/bin/env bash
# Isolated POSIX test suite for scripts/install.sh.
# Exercises installation, backups, SHA-256 verification, rollback, signal traps,
# path hardening, symlink rejection, protected/unknown files, and regressions.
# Never modifies the real user configuration directory.
set -uo pipefail
echo "RUNNING_WITH=${BASH:-bash} ${BASH_VERSION:-unknown}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_SRC="$(cd "$SCRIPT_DIR/.." && pwd -P)"
if [[ -z "$REPO_SRC" || ! -f "$REPO_SRC/MANIFEST.md" || ! -f "$REPO_SRC/scripts/install.sh" ]]; then
  echo "ERROR: could not resolve the repository root from '$SCRIPT_DIR' (refusing to copy an unknown tree)." >&2
  exit 2
fi

# On macOS, /tmp is a symlink to /private/tmp; resolve physical temp root.
BASE_TMP="/tmp"
if [[ -d /private/tmp ]]; then
  BASE_TMP="/private/tmp"
fi
TMP_ROOT="$(mktemp -d "$BASE_TMP/gls_posix_suite_XXXXXX")"
cleanup() {
  chmod -R u+rwx "$TMP_ROOT" 2>/dev/null || true
  rm -rf "$TMP_ROOT"
}
trap cleanup EXIT

REPO_COPY="$TMP_ROOT/repo"
mkdir -p "$REPO_COPY"
cp -R "$REPO_SRC"/. "$REPO_COPY"/
rm -rf "$REPO_COPY/.git"

INSTALLER="$REPO_COPY/scripts/install.sh"
chmod +x "$INSTALLER"

PASSED=0
FAILED=0
SKIPPED=0

pass() { PASSED=$((PASSED + 1)); echo "[PASS] $1"; }
fail() { FAILED=$((FAILED + 1)); echo "[FAIL] $1 :: $2"; }
skip() { SKIPPED=$((SKIPPED + 1)); echo "[SKIP] $1 :: $2"; }

portable_sha256() {
  local target="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$target" | awk '{print $1}' | sed 's/^\\//'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$target" | awk '{print $1}' | sed 's/^\\//'
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$target"
  else
    python -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$target"
  fi
}

REAL_SHA256SUM="$(command -v sha256sum || true)"
REAL_SHASUM="$(command -v shasum || true)"
REAL_CP="$(command -v cp)"

run_install() {
  local out rc
  set +e
  out="$("${BASH:-bash}" "$INSTALLER" "$@" 2>&1)"
  rc=$?
  set -e
  RUN_RC=$rc
  RUN_OUT="$out"
}

# T01: Successful installation (plugin mode)
T1="$TMP_ROOT/t01_plugin"
run_install --mode plugin --target-dir "$T1"
if [[ $RUN_RC -eq 0 && -f "$T1/plugins/continuous-learning/plugin.json" && -f "$T1/plugins/engineering-guardrails/rules/AGENTS.md" && -f "$T1/skills/windows-python-powershell-env/SKILL.md" ]]; then
  pass "T01: Successful plugin installation"
else
  fail "T01: Successful plugin installation" "rc=$RUN_RC"
fi

# T02: Successful installation (skills-only mode)
T2="$TMP_ROOT/t02_skills_only"
run_install --mode skills-only --target-dir "$T2"
if [[ $RUN_RC -eq 0 && -f "$T2/skills/continuous-learning/SKILL.md" && -f "$T2/skills/windows-python-powershell-env/SKILL.md" && ! -e "$T2/plugins" ]]; then
  pass "T02: Successful skills-only installation"
else
  fail "T02: Successful skills-only installation" "rc=$RUN_RC"
fi

# T03: Dry-run creates no files
T3="$TMP_ROOT/t03_dry_run"
run_install --dry-run --mode plugin --target-dir "$T3"
if [[ $RUN_RC -eq 0 && ! -e "$T3" && "$RUN_OUT" == *"[DRY-RUN][NEW]"* ]]; then
  pass "T03: Dry-run creates no files"
else
  fail "T03: Dry-run creates no files" "rc=$RUN_RC"
fi

# T04: Existing file backup + SHA-256 verification
T4="$TMP_ROOT/t04_backup"
run_install --mode skills-only --target-dir "$T4"
SK4="$T4/skills/windows-python-powershell-env/SKILL.md"
printf 'MODIFIED_USER_CUSTOM\n' > "$SK4"
ORIG_HASH="$(portable_sha256 "$SK4")"
SRC_HASH="$(portable_sha256 "$REPO_COPY/skills/windows-python-powershell-env/SKILL.md")"
run_install --mode skills-only --target-dir "$T4" --yes
BAK4="$(find "$T4/skills/windows-python-powershell-env" -name 'SKILL.md.bak.*' | head -n1)"
if [[ $RUN_RC -eq 0 && -n "$BAK4" && "$(portable_sha256 "$BAK4")" == "$ORIG_HASH" && "$(portable_sha256 "$SK4")" == "$SRC_HASH" ]]; then
  pass "T04: Existing file backup and SHA-256 verification"
else
  fail "T04: Existing file backup and SHA-256 verification" "rc=$RUN_RC bak=$BAK4"
fi

# T05: Repeated installation (idempotent skip)
run_install --mode skills-only --target-dir "$T4" --yes
BAK4_COUNT="$(find "$T4/skills/windows-python-powershell-env" -name 'SKILL.md.bak.*' | wc -l)"
if [[ $RUN_RC -eq 0 && "$RUN_OUT" == *"[IDENTICAL][SKIP]"* && "$BAK4_COUNT" -eq 1 ]]; then
  pass "T05: Repeated installation skips identical files without extra backups"
else
  fail "T05: Repeated installation skips identical files without extra backups" "rc=$RUN_RC baks=$BAK4_COUNT"
fi

# T06: Protected personal files preserved even with --yes
T6="$TMP_ROOT/t06_protected"
run_install --mode plugin --target-dir "$T6"
IDX6="$T6/plugins/continuous-learning/skills/continuous-learning/references/learning_index.md"
HIST6="$T6/plugins/continuous-learning/skills/continuous-learning/references/learning_history.md"
PROF6="$T6/plugins/continuous-learning/skills/continuous-learning/references/project_profiles.md"
printf 'PERSONAL_INDEX_KEEP\n' > "$IDX6"
printf 'PERSONAL_HISTORY_KEEP\n' > "$HIST6"
printf 'PERSONAL_PROFILES_KEEP\n' > "$PROF6"
run_install --mode plugin --target-dir "$T6" --yes
if [[ $RUN_RC -eq 0 && "$(cat "$IDX6")" == "PERSONAL_INDEX_KEEP" && "$(cat "$HIST6")" == "PERSONAL_HISTORY_KEEP" && "$(cat "$PROF6")" == "PERSONAL_PROFILES_KEEP" && "$RUN_OUT" == *"[PROTECTED][PRESERVED]"* ]]; then
  pass "T06: Protected personal files preserved byte-for-byte even with --yes"
else
  fail "T06: Protected personal files preserved byte-for-byte even with --yes" "rc=$RUN_RC"
fi

# T07: Unknown existing files preserved untouched
T7="$TMP_ROOT/t07_unknown"
mkdir -p "$T7/skills/my-custom-skill"
printf 'MY_UNKNOWN_SKILL\n' > "$T7/skills/my-custom-skill/SKILL.md"
run_install --mode skills-only --target-dir "$T7" --yes
if [[ $RUN_RC -eq 0 && "$(cat "$T7/skills/my-custom-skill/SKILL.md")" == "MY_UNKNOWN_SKILL" ]]; then
  pass "T07: Unknown existing files preserved untouched"
else
  fail "T07: Unknown existing files preserved untouched" "rc=$RUN_RC"
fi

# T08: Paths containing spaces + missing intermediate parent directories (POSIX-01 regression)
T8="$TMP_ROOT/dir with spaces/.gemini/config"
run_install --mode skills-only --target-dir "$T8"
if [[ $RUN_RC -eq 0 && -f "$T8/skills/windows-python-powershell-env/SKILL.md" ]]; then
  pass "T08: Paths with spaces and missing parent directories succeed"
else
  fail "T08: Paths with spaces and missing parent directories succeed" "rc=$RUN_RC"
fi

# T09: Paths containing single quotes + executable rollback commands (POSIX-01 regression)
T9="$TMP_ROOT/O'Brien dir/.gemini/config"
run_install --mode skills-only --target-dir "$T9"
RB9_CMDS="$(printf '%s\n' "$RUN_OUT" | grep -E "^(rm -f |cp )" || true)"
if [[ $RUN_RC -eq 0 && -n "$RB9_CMDS" ]]; then
  eval "$RB9_CMDS"
  LEFT9="$(find "$T9" -type f | wc -l)"
  if [[ "$LEFT9" -eq 0 ]]; then
    pass "T09: Single-quote path emits executable rollback commands"
  else
    fail "T09: Single-quote path emits executable rollback commands" "leftover=$LEFT9"
  fi
else
  fail "T09: Single-quote path emits executable rollback commands" "rc=$RUN_RC"
fi

# T10: Symlink rejection (target, parent, intermediate, destination file, dangling symlink)
SINK="$TMP_ROOT/sink_dir"
mkdir -p "$SINK"
L10A="$TMP_ROOT/link_target"
ln -s "$SINK" "$L10A"
run_install --mode skills-only --target-dir "$L10A"; RC10A=$RUN_RC
run_install --mode skills-only --target-dir "$L10A/nested"; RC10B=$RUN_RC
T10C="$TMP_ROOT/t10c"
mkdir -p "$T10C"
ln -s "$SINK" "$T10C/skills"
run_install --mode skills-only --target-dir "$T10C"; RC10C=$RUN_RC
T10D="$TMP_ROOT/t10d"
mkdir -p "$T10D/skills/windows-python-powershell-env"
OUTSIDE_F="$TMP_ROOT/outside_secret.md"
printf 'OUTSIDE_KEEP\n' > "$OUTSIDE_F"
ln -s "$OUTSIDE_F" "$T10D/skills/windows-python-powershell-env/SKILL.md"
run_install --mode skills-only --target-dir "$T10D" --yes; RC10D=$RUN_RC
T10E="$TMP_ROOT/t10e"
mkdir -p "$T10E/skills/windows-python-powershell-env"
ln -s "$TMP_ROOT/nonexistent_dangling_target" "$T10E/skills/windows-python-powershell-env/SKILL.md"
run_install --mode skills-only --target-dir "$T10E" --yes; RC10E=$RUN_RC
if [[ $RC10A -ne 0 && $RC10B -ne 0 && $RC10C -ne 0 && $RC10D -ne 0 && $RC10E -ne 0 && "$(ls -A "$SINK" | wc -l)" -eq 0 && "$(cat "$OUTSIDE_F")" == "OUTSIDE_KEEP" ]]; then
  pass "T10: Symlink rejection (target, parent, intermediate, file, dangling)"
else
  fail "T10: Symlink rejection" "rcs=$RC10A,$RC10B,$RC10C,$RC10D,$RC10E"
fi

# T11: Path traversal, filesystem root, and newline control char rejection (POSIX-06 / P461-05)
run_install --dry-run --target-dir "$TMP_ROOT/../escape"; RC11A=$RUN_RC; OUT11A="$RUN_OUT"
run_install --dry-run --target-dir "/"; RC11B=$RUN_RC; OUT11B="$RUN_OUT"
run_install --dry-run --target-dir $'/tmp/bad\npath'; RC11C=$RUN_RC; OUT11C="$RUN_OUT"
if [[ $RC11A -eq 2 && "$OUT11A" == *"Unsafe path traversal"* && "$OUT11A" == *"FAILURE RECOVERY REPORT"* && \
      $RC11B -eq 2 && "$OUT11B" == *"Unsafe target directory rejected"* && "$OUT11B" == *"FAILURE RECOVERY REPORT"* && \
      $RC11C -ne 0 && "$OUT11C" == *"Unsafe control character"* && "$OUT11C" == *"FAILURE RECOVERY REPORT"* ]]; then
  pass "T11: Path traversal, root target, and control characters rejected with explicit errors"
else
  fail "T11: Path traversal, root target, and control characters rejected" "rcs=$RC11A,$RC11B,$RC11C"
fi

# T12: Rollback after simulated new-file copy failure preserves pre-existing files
SHIM12="$TMP_ROOT/shim12"
mkdir -p "$SHIM12"
export REAL_CP
cat > "$SHIM12/cp" <<'EOF'
#!/usr/bin/env bash
COUNT_FILE="${SHIM12_COUNT}"
n=0
[[ -f "$COUNT_FILE" ]] && n=$(cat "$COUNT_FILE")
n=$((n + 1))
echo "$n" > "$COUNT_FILE"
if [[ $n -ge 4 ]]; then
  echo "Simulated cp I/O failure on copy $n" >&2
  exit 1
fi
exec "$REAL_CP" "$@"
EOF
chmod +x "$SHIM12/cp"
T12="$TMP_ROOT/t12_copy_fail"
mkdir -p "$T12/skills/preexisting"
printf 'KEEP_PRE\n' > "$T12/skills/preexisting/SKILL.md"
export SHIM12_COUNT="$TMP_ROOT/shim12_count"
PATH="$SHIM12:$PATH" run_install --mode skills-only --target-dir "$T12"
RB12="$(printf '%s\n' "$RUN_OUT" | grep -E "^(rm -f |cp )" || true)"
eval "$RB12"
LEFT12="$(find "$T12" -type f | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"FAILURE RECOVERY REPORT"* && "$LEFT12" -eq 1 && "$(cat "$T12/skills/preexisting/SKILL.md")" == "KEEP_PRE" ]]; then
  pass "T12: Rollback after simulated new-file copy failure preserves pre-existing files"
else
  fail "T12: Rollback after simulated new-file copy failure" "rc=$RUN_RC left=$LEFT12"
fi

# T13: Rollback after simulated replacement copy failure restores original file (POSIX-04 regression)
T13="$TMP_ROOT/t13_replace_fail"
run_install --mode skills-only --target-dir "$T13"
SK13="$T13/skills/windows-python-powershell-env/SKILL.md"
printf 'MODIFIED_13\n' > "$SK13"
SHIM13="$TMP_ROOT/shim13"
mkdir -p "$SHIM13"
export REAL_CP
cat > "$SHIM13/cp" <<'EOF'
#!/usr/bin/env bash
dest="${!#}"
if [[ "$dest" == *"windows-python-powershell-env/SKILL.md" ]]; then
  printf 'CORRUPTED_PARTIAL' > "$dest"
  echo "Simulated cp failure during replacement" >&2
  exit 1
fi
exec "$REAL_CP" "$@"
EOF
chmod +x "$SHIM13/cp"
PATH="$SHIM13:$PATH" run_install --mode skills-only --target-dir "$T13" --yes
RB13="$(printf '%s\n' "$RUN_OUT" | grep -E "^(rm -f |cp )" || true)"
if [[ -n "$RB13" ]]; then
  eval "$RB13"
fi
if [[ $RUN_RC -ne 0 && -n "$RB13" && "$(cat "$SK13")" == "MODIFIED_13" ]]; then
  pass "T13: Rollback after replacement copy failure restores original file"
else
  fail "T13: Rollback after replacement copy failure restores original file" "rc=$RUN_RC content=$(cat "$SK13")"
fi

# T14: Rollback after post-copy checksum mismatch preserves backup and restores (POSIX-04, P461-01 portable shim)
SHIM14="$TMP_ROOT/shim14"
mkdir -p "$SHIM14"
export SHIM14_FLAG="$TMP_ROOT/shim14_seen_bak"
export REAL_SHA256SUM REAL_SHASUM
if [[ -n "$REAL_SHA256SUM" ]]; then
  cat > "$SHIM14/sha256sum" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *".bak."* ]]; then
  touch "$SHIM14_FLAG"
elif [[ -f "$SHIM14_FLAG" && "$1" == *"/t14_hash_fail/skills/windows-python-powershell-env/SKILL.md" ]]; then
  echo "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff  $1"
  exit 0
fi
exec "$REAL_SHA256SUM" "$@"
EOF
  chmod +x "$SHIM14/sha256sum"
fi
if [[ -n "$REAL_SHASUM" ]]; then
  cat > "$SHIM14/shasum" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *".bak."* ]]; then
  touch "$SHIM14_FLAG"
elif [[ -f "$SHIM14_FLAG" && "$target" == *"/t14_hash_fail/skills/windows-python-powershell-env/SKILL.md" ]]; then
  echo "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff  $target"
  exit 0
fi
exec "$REAL_SHASUM" "$@"
EOF
  chmod +x "$SHIM14/shasum"
fi
T14="$TMP_ROOT/t14_hash_fail"
run_install --mode skills-only --target-dir "$T14"
SK14="$T14/skills/windows-python-powershell-env/SKILL.md"
printf 'MODIFIED_14\n' > "$SK14"
PATH="$SHIM14:$PATH" run_install --mode skills-only --target-dir "$T14" --yes
RB14="$(printf '%s\n' "$RUN_OUT" | grep -E "^cp " || true)"
if [[ $RUN_RC -ne 0 && -n "$RB14" && "$RUN_OUT" == *"Post-copy hash mismatch"* ]]; then
  eval "$RB14"
  if [[ "$(cat "$SK14")" == "MODIFIED_14" ]]; then
    pass "T14: Rollback after post-copy checksum mismatch restores backup (portable shim)"
  else
    fail "T14: Rollback after post-copy checksum mismatch restores backup" "restored=$(cat "$SK14")"
  fi
else
  fail "T14: Rollback after post-copy checksum mismatch restores backup" "rc=$RUN_RC rb14=$RB14"
fi

# T15: Backup hash mismatch aborts before modifying destination (P461-01 portable shim)
SHIM15="$TMP_ROOT/shim15"
mkdir -p "$SHIM15"
if [[ -n "$REAL_SHA256SUM" ]]; then
  cat > "$SHIM15/sha256sum" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *".bak."* ]]; then
  echo "0000000000000000000000000000000000000000000000000000000000000000  $1"
  exit 0
fi
exec "$REAL_SHA256SUM" "$@"
EOF
  chmod +x "$SHIM15/sha256sum"
fi
if [[ -n "$REAL_SHASUM" ]]; then
  cat > "$SHIM15/shasum" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *".bak."* ]]; then
  echo "0000000000000000000000000000000000000000000000000000000000000000  $target"
  exit 0
fi
exec "$REAL_SHASUM" "$@"
EOF
  chmod +x "$SHIM15/shasum"
fi
T15="$TMP_ROOT/t15_bak_hash_fail"
run_install --mode skills-only --target-dir "$T15"
SK15="$T15/skills/windows-python-powershell-env/SKILL.md"
printf 'MODIFIED_15\n' > "$SK15"
PATH="$SHIM15:$PATH" run_install --mode skills-only --target-dir "$T15" --yes
if [[ $RUN_RC -ne 0 && "$(cat "$SK15")" == "MODIFIED_15" && "$RUN_OUT" == *"Backup creation or hash verification failed"* ]]; then
  pass "T15: Backup hash mismatch aborts safely without modifying destination (portable shim)"
else
  fail "T15: Backup hash mismatch aborts safely" "rc=$RUN_RC"
fi

# T16: Pre-planted backup symlink rejected without overwriting outside file (POSIX-04 regression)
T16="$TMP_ROOT/t16_bak_symlink"
run_install --mode skills-only --target-dir "$T16"
SK16="$T16/skills/windows-python-powershell-env/SKILL.md"
printf 'MODIFIED_16\n' > "$SK16"
OUTSIDE16="$TMP_ROOT/outside_bak_target.txt"
printf 'DO_NOT_OVERWRITE\n' > "$OUTSIDE16"
SHIM16="$TMP_ROOT/shim16"
mkdir -p "$SHIM16"
cat > "$SHIM16/date" <<'EOF'
#!/usr/bin/env bash
echo "20261126_120000"
EOF
chmod +x "$SHIM16/date"
ln -s "$OUTSIDE16" "${SK16}.bak.20261126_120000"
PATH="$SHIM16:$PATH" run_install --mode skills-only --target-dir "$T16" --yes
if [[ $RUN_RC -ne 0 && "$(cat "$OUTSIDE16")" == "DO_NOT_OVERWRITE" && "$RUN_OUT" == *"Backup destination already exists or is a symlink"* ]]; then
  pass "T16: Pre-planted backup symlink rejected safely"
else
  fail "T16: Pre-planted backup symlink rejected safely" "rc=$RUN_RC outside=$(cat "$OUTSIDE16")"
fi

# T17: Interactive y/y and EOF [y/N] prompt handling (POSIX-02 regression)
T17="$TMP_ROOT/t17_interactive"
run_install --mode skills-only --target-dir "$T17"
SK17A="$T17/skills/continuous-learning/SKILL.md"
SK17B="$T17/skills/windows-python-powershell-env/SKILL.md"
printf 'MOD_17A\n' > "$SK17A"
printf 'MOD_17B\n' > "$SK17B"
set +e
OUT17="$(printf 'y\ny\n' | "${BASH:-bash}" "$INSTALLER" --mode skills-only --target-dir "$T17" 2>&1)"
RC17=$?
set -e
REPLACED_17A="$(cat "$SK17A")"
REPLACED_17B="$(cat "$SK17B")"
printf 'MOD_17A_KEEP\n' > "$SK17A"
set +e
OUT17_EOF="$("${BASH:-bash}" "$INSTALLER" --mode skills-only --target-dir "$T17" </dev/null 2>&1)"
RC17_EOF=$?
set -e
if [[ $RC17 -eq 0 && "$REPLACED_17A" != "MOD_17A" && "$REPLACED_17B" != "MOD_17B" && "$(cat "$SK17A")" == "MOD_17A_KEEP" && $RC17_EOF -eq 0 && "$OUT17_EOF" == *"[SKIPPED]"* ]]; then
  pass "T17: Interactive y/y replaces files and EOF defaults safely to skip"
else
  fail "T17: Interactive prompt handling" "rc17=$RC17 rc17_eof=$RC17_EOF"
fi

# T18: Special file (FIFO) rejected safely without hanging (POSIX-06 regression)
T18="$TMP_ROOT/t18_fifo"
mkdir -p "$T18/skills/windows-python-powershell-env"
mkfifo "$T18/skills/windows-python-powershell-env/SKILL.md"
run_install --mode skills-only --target-dir "$T18" --yes
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"not a regular file"* ]]; then
  pass "T18: Special file (FIFO) destination rejected safely"
else
  fail "T18: Special file (FIFO) destination rejected safely" "rc=$RUN_RC"
fi

# T19: Interrupt / signal handling (SIGTERM during copy)
SHIM19="$TMP_ROOT/shim19"
mkdir -p "$SHIM19"
export REAL_CP
cat > "$SHIM19/cp" <<'EOF'
#!/usr/bin/env bash
COUNT_FILE="${SHIM19_COUNT}"
n=0
[[ -f "$COUNT_FILE" ]] && n=$(cat "$COUNT_FILE")
n=$((n + 1))
echo "$n" > "$COUNT_FILE"
if [[ $n -eq 3 ]]; then
  kill -TERM "$PPID"
  sleep 1
fi
exec "$REAL_CP" "$@"
EOF
chmod +x "$SHIM19/cp"
T19="$TMP_ROOT/t19_signal"
export SHIM19_COUNT="$TMP_ROOT/shim19_count"
set +e
OUT19="$(PATH="$SHIM19:$PATH" "${BASH:-bash}" "$INSTALLER" --mode skills-only --target-dir "$T19" 2>&1)"
RC19=$?
set -e
if [[ $RC19 -eq 143 && "$OUT19" == *"FAILURE RECOVERY REPORT"* && "$OUT19" == *"Interrupted by signal TERM"* && "$OUT19" == *"rm -f "* ]]; then
  pass "T19: SIGTERM interrupt triggers trap (exit=143) and prints recovery instructions"
else
  fail "T19: SIGTERM interrupt triggers trap" "rc=$RC19"
fi

# T20: shasum / Python hashlib fallback (when sha256sum unavailable) + SIGINT trap (exit=130)
SHIM20="$TMP_ROOT/shim20"
mkdir -p "$SHIM20"
for bin_dir_cmd in bash python3 cp mv mkdir dirname basename date awk rm ls cat wc find touch mkfifo sed mktemp env; do
  p="$(command -v "$bin_dir_cmd" || true)"
  [[ -n "$p" ]] && ln -s "$p" "$SHIM20/$bin_dir_cmd"
done
T20A="$TMP_ROOT/t20_shasum"
T20B="$TMP_ROOT/t20_pyhash"
RC20A=0
if [[ -n "$REAL_SHASUM" ]]; then
  ln -s "$REAL_SHASUM" "$SHIM20/shasum"
  set +e
  OUT20A="$(PATH="$SHIM20" "${BASH:-bash}" "$INSTALLER" --mode skills-only --target-dir "$T20A" 2>&1)"
  RC20A=$?
  set -e
  rm -f "$SHIM20/shasum"
else
  echo "[INFO] T20A: shasum not present in PATH; skipping shasum-only fallback subcheck"
fi
set +e
OUT20B="$(PATH="$SHIM20" "${BASH:-bash}" "$INSTALLER" --mode skills-only --target-dir "$T20B" 2>&1)"
RC20B=$?
set -e
# SIGINT trap check
SHIM20_INT="$TMP_ROOT/shim20_int"
mkdir -p "$SHIM20_INT"
export REAL_CP
cat > "$SHIM20_INT/cp" <<'EOF'
#!/usr/bin/env bash
COUNT_FILE="${SHIM20_INT_COUNT}"
n=0
[[ -f "$COUNT_FILE" ]] && n=$(cat "$COUNT_FILE")
n=$((n + 1))
echo "$n" > "$COUNT_FILE"
if [[ $n -eq 2 ]]; then
  kill -INT "$PPID"
  sleep 1
fi
exec "$REAL_CP" "$@"
EOF
chmod +x "$SHIM20_INT/cp"
export SHIM20_INT_COUNT="$TMP_ROOT/shim20_int_count"
T20C="$TMP_ROOT/t20_sigint"
set +e
OUT20C="$(PATH="$SHIM20_INT:$PATH" "${BASH:-bash}" "$INSTALLER" --mode skills-only --target-dir "$T20C" 2>&1)"
RC20C=$?
set -e
if [[ $RC20A -eq 0 && $RC20B -eq 0 && -f "$T20B/skills/windows-python-powershell-env/SKILL.md" && $RC20C -eq 130 && "$OUT20C" == *"Interrupted by signal INT"* ]]; then
  pass "T20: shasum/Python SHA-256 fallbacks and SIGINT trap (exit=130) work"
else
  fail "T20: shasum/Python SHA-256 fallbacks and SIGINT trap" "rc20a=$RC20A rc20b=$RC20B rc20c=$RC20C"
fi

# T21: New-file post-copy checksum mismatch records partial file in rollback (P461-05)
SHIM21="$TMP_ROOT/shim21"
mkdir -p "$SHIM21"
export REAL_SHA256SUM REAL_SHASUM
if [[ -n "$REAL_SHA256SUM" ]]; then
  cat > "$SHIM21/sha256sum" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *"/t21_new_hash_fail/"* ]]; then
  echo "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff  $1"
  exit 0
fi
exec "$REAL_SHA256SUM" "$@"
EOF
  chmod +x "$SHIM21/sha256sum"
fi
if [[ -n "$REAL_SHASUM" ]]; then
  cat > "$SHIM21/shasum" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *"/t21_new_hash_fail/"* ]]; then
  echo "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff  $target"
  exit 0
fi
exec "$REAL_SHASUM" "$@"
EOF
  chmod +x "$SHIM21/shasum"
fi
T21="$TMP_ROOT/t21_new_hash_fail"
mkdir -p "$T21/skills/existing-keep"
printf 'KEEP_T21\n' > "$T21/skills/existing-keep/SKILL.md"
PATH="$SHIM21:$PATH" run_install --mode skills-only --target-dir "$T21"
RB21="$(printf '%s\n' "$RUN_OUT" | grep -E "^rm -f " || true)"
RB21_COUNT="$(printf '%s\n' "$RB21" | sed '/^$/d' | wc -l)"
if [[ -n "$RB21" ]]; then
  eval "$RB21"
fi
LEFT21="$(find "$T21" -type f | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"Hash verification failed on newly created file"* && "$RUN_OUT" == *"FAILURE RECOVERY REPORT"* && "$RB21_COUNT" -eq 1 && "$LEFT21" -eq 1 && "$(cat "$T21/skills/existing-keep/SKILL.md")" == "KEEP_T21" ]]; then
  pass "T21: New-file post-copy hash mismatch records partial file and rollback removes only it"
else
  fail "T21: New-file post-copy hash mismatch" "rc=$RUN_RC rb_count=$RB21_COUNT left=$LEFT21"
fi

# T22: New-file partial cp failure records partial file in rollback (P461-05)
SHIM22="$TMP_ROOT/shim22"
mkdir -p "$SHIM22"
cat > "$SHIM22/cp" <<'EOF'
#!/usr/bin/env bash
dest="${!#}"
printf 'PARTIAL_NEW_CORRUPT' > "$dest"
echo "Simulated new-file cp I/O failure" >&2
exit 1
EOF
chmod +x "$SHIM22/cp"
T22="$TMP_ROOT/t22_new_cp_partial"
PATH="$SHIM22:$PATH" run_install --mode skills-only --target-dir "$T22"
RB22="$(printf '%s\n' "$RUN_OUT" | grep -E "^rm -f " || true)"
if [[ -n "$RB22" ]]; then
  eval "$RB22"
fi
LEFT22="$(find "$T22" -type f | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"Copy failed while creating new file"* && -n "$RB22" && "$LEFT22" -eq 0 ]]; then
  pass "T22: New-file partial cp failure records partial file and rollback cleans it up"
else
  fail "T22: New-file partial cp failure" "rc=$RUN_RC left=$LEFT22 rb22=$RB22"
fi

# T23: Empty HOME without --target-dir fails closed with exit=2 (P461-05)
set +e
OUT23="$(HOME="" "${BASH:-bash}" "$INSTALLER" --dry-run --mode skills-only 2>&1)"
RC23=$?
set -e
if [[ $RC23 -eq 2 && "$OUT23" == *"UNRESOLVED_PATH: HOME is unset"* && "$OUT23" == *"FAILURE RECOVERY REPORT"* && "$OUT23" != *"[PRE-FLIGHT]"* ]]; then
  pass "T23: Empty HOME without --target-dir rejected cleanly (exit=2)"
else
  fail "T23: Empty HOME without --target-dir" "rc=$RC23"
fi

# T24: Directory at destination file path (-d dest) rejected safely (P461-05)
T24="$TMP_ROOT/t24_dir_at_dest"
mkdir -p "$T24/skills/windows-python-powershell-env/SKILL.md"
printf 'SENTINEL_DIR_KEEP\n' > "$T24/skills/windows-python-powershell-env/SKILL.md/keep.txt"
run_install --mode skills-only --target-dir "$T24" --yes
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"directory exists where file expected"* && "$(cat "$T24/skills/windows-python-powershell-env/SKILL.md/keep.txt")" == "SENTINEL_DIR_KEEP" ]]; then
  pass "T24: Directory existing at destination file path rejected without mutation"
else
  fail "T24: Directory existing at destination file path" "rc=$RUN_RC"
fi

# T25: BACKUP_CREATE failure aborts before modifying destination (P461-05)
T25="$TMP_ROOT/t25_backup_create_fail"
run_install --mode skills-only --target-dir "$T25"
SK25="$T25/skills/windows-python-powershell-env/SKILL.md"
printf 'MODIFIED_25\n' > "$SK25"
SHIM25="$TMP_ROOT/shim25"
mkdir -p "$SHIM25"
cat > "$SHIM25/cp" <<'EOF'
#!/usr/bin/env bash
dest="${!#}"
if [[ "$dest" == *".bak."* ]]; then
  echo "Simulated backup cp failure" >&2
  exit 1
fi
exec "$REAL_CP" "$@"
EOF
chmod +x "$SHIM25/cp"
PATH="$SHIM25:$PATH" run_install --mode skills-only --target-dir "$T25" --yes
BAK25_COUNT="$(find "$T25/skills/windows-python-powershell-env" -name '*.bak.*' | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"Backup creation failed"* && "$RUN_OUT" == *"FAILED BACKUP_CREATE"* && "$(cat "$SK25")" == "MODIFIED_25" && "$BAK25_COUNT" -eq 0 ]]; then
  pass "T25: BACKUP_CREATE failure aborts safely without touching destination"
else
  fail "T25: BACKUP_CREATE failure" "rc=$RUN_RC baks=$BAK25_COUNT"
fi

# T26: Malformed checksum digest and checksum command failure fail closed (P461-01 / Task A)
SHIM26A="$TMP_ROOT/shim26a"
mkdir -p "$SHIM26A"
cat > "$SHIM26A/sha256sum" <<'EOF'
#!/usr/bin/env bash
echo "NOT_A_VALID_HEX_DIGEST  $1"
EOF
cat > "$SHIM26A/shasum" <<'EOF'
#!/usr/bin/env bash
echo "NOT_A_VALID_HEX_DIGEST  ${!#}"
EOF
chmod +x "$SHIM26A/sha256sum" "$SHIM26A/shasum"
T26A="$TMP_ROOT/t26a_malformed_hash"
PATH="$SHIM26A:$PATH" run_install --mode skills-only --target-dir "$T26A"
RC26A=$RUN_RC; OUT26A="$RUN_OUT"

SHIM26B="$TMP_ROOT/shim26b"
mkdir -p "$SHIM26B"
cat > "$SHIM26B/sha256sum" <<'EOF'
#!/usr/bin/env bash
echo "Simulated checksum binary failure" >&2
exit 1
EOF
cat > "$SHIM26B/shasum" <<'EOF'
#!/usr/bin/env bash
echo "Simulated checksum binary failure" >&2
exit 1
EOF
chmod +x "$SHIM26B/sha256sum" "$SHIM26B/shasum"
T26B="$TMP_ROOT/t26b_cmd_fail"
PATH="$SHIM26B:$PATH" run_install --mode skills-only --target-dir "$T26B"
RC26B=$RUN_RC; OUT26B="$RUN_OUT"
if [[ $RC26A -ne 0 && "$OUT26A" == *"Failed to compute valid SHA-256 digest"* && ! -e "$T26A" && $RC26B -ne 0 && "$OUT26B" == *"Simulated checksum binary failure"* && ! -e "$T26B" ]]; then
  pass "T26: Malformed digest and checksum command failure fail closed"
else
  fail "T26: Malformed digest and checksum command failure" "rc26a=$RC26A rc26b=$RC26B"
fi

# T27: shasum -a 256 shim path with sha256sum hidden from PATH (P461-01 macOS-style checksum path)
if [[ -n "$REAL_SHASUM" ]]; then
  SHIM27="$TMP_ROOT/shim27"
  mkdir -p "$SHIM27"
  for bin_dir_cmd in bash python3 cp mv mkdir dirname basename date awk rm ls cat wc find touch mkfifo sed grep mktemp env; do
    p="$(command -v "$bin_dir_cmd" || true)"
    [[ -n "$p" ]] && ln -s "$p" "$SHIM27/$bin_dir_cmd"
  done
  export SHIM27_FLAG="$TMP_ROOT/shim27_seen_bak"
  cat > "$SHIM27/shasum" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *".bak."* ]]; then
  touch "$SHIM27_FLAG"
elif [[ -f "$SHIM27_FLAG" && "$target" == *"/t27_shasum_shim/skills/windows-python-powershell-env/SKILL.md" ]]; then
  echo "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff  $target"
  exit 0
fi
exec "$REAL_SHASUM" "$@"
EOF
  chmod +x "$SHIM27/shasum"
  T27="$TMP_ROOT/t27_shasum_shim"
  PATH="$SHIM27" run_install --mode skills-only --target-dir "$T27"
  SK27="$T27/skills/windows-python-powershell-env/SKILL.md"
  printf 'MODIFIED_27\n' > "$SK27"
  PATH="$SHIM27" run_install --mode skills-only --target-dir "$T27" --yes
  RB27="$(printf '%s\n' "$RUN_OUT" | grep -E "^cp " || true)"
  if [[ $RUN_RC -ne 0 && -n "$RB27" && "$RUN_OUT" == *"Post-copy hash mismatch"* ]]; then
    eval "$RB27"
    if [[ "$(cat "$SK27")" == "MODIFIED_27" ]]; then
      pass "T27: shasum -a 256 mismatch shim detects error and restores backup"
    else
      fail "T27: shasum -a 256 mismatch shim" "restored=$(cat "$SK27")"
    fi
  else
    fail "T27: shasum -a 256 mismatch shim" "rc=$RUN_RC rb27=$RB27"
  fi
else
  echo "[INFO] T27: shasum not present in PATH; skipping shasum-only shim test"
fi

# T28: P461-02 enumeration producer failure & malformed/unterminated output fail closed
REAL_PY="$(command -v python3 || command -v python)"
export REAL_PY
SHIM28A="$TMP_ROOT/shim28a"
mkdir -p "$SHIM28A"
cat > "$SHIM28A/python3" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "-c" && "$2" == *"os.walk"* ]]; then
  echo "Simulated Python enumeration crash" >&2
  exit 1
fi
exec "$REAL_PY" "$@"
EOF
chmod +x "$SHIM28A/python3"
T28A="$TMP_ROOT/t28a_enum_crash"
mkdir -p "$T28A/skills/preexisting"
printf 'KEEP_28A\n' > "$T28A/skills/preexisting/SKILL.md"
PATH="$SHIM28A:$PATH" run_install --mode skills-only --target-dir "$T28A"
RC28A=$RUN_RC; OUT28A="$RUN_OUT"

SHIM28B="$TMP_ROOT/shim28b"
mkdir -p "$SHIM28B"
cat > "$SHIM28B/python3" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "-c" && "$2" == *"os.walk"* ]]; then
  printf '/nonexistent/malformed_no_nul'
  exit 0
fi
exec "$REAL_PY" "$@"
EOF
chmod +x "$SHIM28B/python3"
T28B="$TMP_ROOT/t28b_enum_malformed"
PATH="$SHIM28B:$PATH" run_install --mode skills-only --target-dir "$T28B"
RC28B=$RUN_RC; OUT28B="$RUN_OUT"

SHIM28C="$TMP_ROOT/shim28c"
mkdir -p "$SHIM28C"
cat > "$SHIM28C/python3" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "-c" && "$2" == *"os.walk"* ]]; then
  base="$4"
  printf 'P:%s\0P:%s\0' "$base/ml-nlp-eval-integrity/SKILL.md" "$base/nlp-span-coreference-qa/SKILL.md"
  exit 1
fi
exec "$REAL_PY" "$@"
EOF
chmod +x "$SHIM28C/python3"
T28C="$TMP_ROOT/t28c_partial_stream"
mkdir -p "$T28C/skills/preexisting"
printf 'KEEP_28C\n' > "$T28C/skills/preexisting/SKILL.md"
PATH="$SHIM28C:$PATH" run_install --mode skills-only --target-dir "$T28C"
RC28C=$RUN_RC; OUT28C="$RUN_OUT"
RB28C="$(printf '%s\n' "$OUT28C" | grep -E "^rm -f " || true)"
[[ -n "$RB28C" ]] && eval "$RB28C"
LEFT28C="$(find "$T28C" -type f | wc -l)"
if [[ $RC28A -ne 0 && "$OUT28A" == *"terminated prematurely"* && "$(cat "$T28A/skills/preexisting/SKILL.md")" == "KEEP_28A" && \
      $RC28B -ne 0 && "$OUT28B" == *"terminated prematurely"* && ! -e "$T28B" && \
      $RC28C -ne 0 && "$OUT28C" == *"terminated prematurely"* && -n "$RB28C" && "$LEFT28C" -eq 1 && "$(cat "$T28C/skills/preexisting/SKILL.md")" == "KEEP_28C" ]]; then
  pass "T28: Enumeration crash, malformed output, and partial stream fail closed with rollback"
else
  fail "T28: Enumeration crash, malformed output, and partial stream" "rcs=$RC28A,$RC28B,$RC28C left28c=$LEFT28C"
fi

# T29: P461-02 TOCTOU source file removal between preflight and map_tree fails closed
SHIM29="$TMP_ROOT/shim29"
mkdir -p "$SHIM29"
export REPO_COPY
cat > "$SHIM29/python3" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *"validate_package.py"* ]]; then
  "$REAL_PY" "$@"
  rc=$?
  rm -f "$REPO_COPY/skills/windows-python-powershell-env/SKILL.md"
  exit $rc
fi
exec "$REAL_PY" "$@"
EOF
chmod +x "$SHIM29/python3"
T29="$TMP_ROOT/t29_toctou_delete"
PATH="$SHIM29:$PATH" run_install --mode skills-only --target-dir "$T29"
cp "$REPO_SRC/skills/windows-python-powershell-env/SKILL.md" "$REPO_COPY/skills/windows-python-powershell-env/SKILL.md"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"Source tree changed after preflight"* && ! -e "$T29" ]]; then
  pass "T29: TOCTOU source file removal between preflight and map_tree fails closed"
else
  fail "T29: TOCTOU source file removal" "rc=$RUN_RC"
fi

# T30: P461-02 unreadable source directory (chmod 000 after preflight) fails closed
if [[ "$(id -u)" -eq 0 ]]; then
  skip "T30: Unreadable source subdirectory during enumeration" "running as root; chmod 000 does not restrict root, so this test cannot be exercised"
else
  SHIM30="$TMP_ROOT/shim30"
  mkdir -p "$SHIM30"
  cat > "$SHIM30/python3" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *"validate_package.py"* ]]; then
  "$REAL_PY" "$@"
  rc=$?
  chmod 000 "$REPO_COPY/skills/windows-python-powershell-env"
  exit $rc
fi
exec "$REAL_PY" "$@"
EOF
  chmod +x "$SHIM30/python3"
  T30="$TMP_ROOT/t30_chmod000"
  PATH="$SHIM30:$PATH" run_install --mode skills-only --target-dir "$T30"
  chmod 755 "$REPO_COPY/skills/windows-python-powershell-env"
  if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"Source file enumeration failed"* && ! -e "$T30" ]]; then
    pass "T30: Unreadable source subdirectory during enumeration fails closed"
  else
    fail "T30: Unreadable source subdirectory during enumeration" "rc=$RUN_RC"
  fi
fi

# SH-PARTIAL-BACKUP: Partial backup cp failure cleans staging backup & preserves destination
T31="$TMP_ROOT/sh_partial_backup"
run_install --mode skills-only --target-dir "$T31"
SK31="$T31/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_PARTIAL_BAK\n' > "$SK31"
ORIG31_HASH="$(portable_sha256 "$SK31")"
SHIM31="$TMP_ROOT/shim31"
mkdir -p "$SHIM31"
export REAL_CP
cat > "$SHIM31/cp" <<'EOF'
#!/usr/bin/env bash
dest="${!#}"
if [[ "$dest" == *".bak."*".tmp."* ]]; then
  printf 'PARTIAL_BAK_CORRUPT' > "$dest"
  echo "Simulated partial backup cp failure" >&2
  exit 1
fi
exec "$REAL_CP" "$@"
EOF
chmod +x "$SHIM31/cp"
PATH="$SHIM31:$PATH" run_install --mode skills-only --target-dir "$T31" --yes
BAK31_COUNT="$(find "$T31/skills/windows-python-powershell-env" -name 'SKILL.md.bak*' | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"FAILED BACKUP_CREATE"* && "$RUN_OUT" == *"CLEANED_STAGING_BACKUP"* && "$BAK31_COUNT" -eq 0 && "$(portable_sha256 "$SK31")" == "$ORIG31_HASH" ]]; then
  pass "SH-PARTIAL-BACKUP: Partial backup write cleaned and reported with destination untouched"
else
  fail "SH-PARTIAL-BACKUP: Partial backup write" "rc=$RUN_RC baks=$BAK31_COUNT"
fi

# SH-BACKUP-HASH: Malformed/mismatched backup digest cleans staging backup & fails closed
T32="$TMP_ROOT/sh_backup_hash"
run_install --mode skills-only --target-dir "$T32"
SK32="$T32/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_BAK_HASH\n' > "$SK32"
ORIG32_HASH="$(portable_sha256 "$SK32")"
SHIM32="$TMP_ROOT/shim32"
mkdir -p "$SHIM32"
if [[ -n "$REAL_SHA256SUM" ]]; then
  cat > "$SHIM32/sha256sum" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *".bak."* ]]; then
  echo "MALFORMED_BACKUP_DIGEST  $1"
  exit 0
fi
exec "$REAL_SHA256SUM" "$@"
EOF
  chmod +x "$SHIM32/sha256sum"
fi
if [[ -n "$REAL_SHASUM" ]]; then
  cat > "$SHIM32/shasum" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *".bak."* ]]; then
  echo "MALFORMED_BACKUP_DIGEST  $target"
  exit 0
fi
exec "$REAL_SHASUM" "$@"
EOF
  chmod +x "$SHIM32/shasum"
fi
PATH="$SHIM32:$PATH" run_install --mode skills-only --target-dir "$T32" --yes
BAK32_COUNT="$(find "$T32/skills/windows-python-powershell-env" -name 'SKILL.md.bak*' | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"FAILED BACKUP_VERIFY"* && "$RUN_OUT" == *"CLEANED_STAGING_BACKUP"* && "$BAK32_COUNT" -eq 0 && "$(portable_sha256 "$SK32")" == "$ORIG32_HASH" ]]; then
  pass "SH-BACKUP-HASH: Malformed backup digest cleaned staging backup and preserved destination"
else
  fail "SH-BACKUP-HASH: Malformed backup digest" "rc=$RUN_RC baks=$BAK32_COUNT"
fi

# SH-PARTIAL-REPLACE: Partial replacement cp failure emits verified backup restore & recovers exact SHA-256
T33="$TMP_ROOT/sh_partial_replace"
run_install --mode skills-only --target-dir "$T33"
SK33="$T33/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_PARTIAL_REPLACE\n' > "$SK33"
ORIG33_HASH="$(portable_sha256 "$SK33")"
SHIM33="$TMP_ROOT/shim33"
mkdir -p "$SHIM33"
cat > "$SHIM33/cp" <<'EOF'
#!/usr/bin/env bash
dest="${!#}"
if [[ "$dest" == *"windows-python-powershell-env/SKILL.md" ]]; then
  printf 'CORRUPTED_REPLACE_BYTES' > "$dest"
  echo "Simulated replacement cp failure" >&2
  exit 1
fi
exec "$REAL_CP" "$@"
EOF
chmod +x "$SHIM33/cp"
PATH="$SHIM33:$PATH" run_install --mode skills-only --target-dir "$T33" --yes
RB33="$(printf '%s\n' "$RUN_OUT" | grep -E "^cp " || true)"
[[ -n "$RB33" ]] && eval "$RB33"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"BACKUP_VERIFIED"* && "$RUN_OUT" == *"REPLACEMENT_STARTED"* && "$RUN_OUT" == *"FAILED COPY_REPLACE"* && -n "$RB33" && "$(portable_sha256 "$SK33")" == "$ORIG33_HASH" ]]; then
  pass "SH-PARTIAL-REPLACE: Partial replacement failure restores exact original bytes from verified backup"
else
  fail "SH-PARTIAL-REPLACE: Partial replacement failure" "rc=$RUN_RC rb33=$RB33"
fi

# SH-SOURCE-PARITY: Extra unexpected file & symlink injected in source tree after preflight fail closed
SHIM34A="$TMP_ROOT/shim34a"
mkdir -p "$SHIM34A"
cat > "$SHIM34A/python3" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *"validate_package.py"* ]]; then
  "$REAL_PY" "$@"
  rc=$?
  printf 'UNEXPECTED_EXTRA\n' > "$REPO_COPY/skills/unexpected_extra.md"
  exit $rc
fi
exec "$REAL_PY" "$@"
EOF
chmod +x "$SHIM34A/python3"
T34A="$TMP_ROOT/sh_source_extra"
PATH="$SHIM34A:$PATH" run_install --mode skills-only --target-dir "$T34A"
RC34A=$RUN_RC; OUT34A="$RUN_OUT"
rm -f "$REPO_COPY/skills/unexpected_extra.md"

SHIM34B="$TMP_ROOT/shim34b"
mkdir -p "$SHIM34B"
cat > "$SHIM34B/python3" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *"validate_package.py"* ]]; then
  "$REAL_PY" "$@"
  rc=$?
  ln -s "$REPO_COPY/README.md" "$REPO_COPY/skills/injected_link.md"
  exit $rc
fi
exec "$REAL_PY" "$@"
EOF
chmod +x "$SHIM34B/python3"
T34B="$TMP_ROOT/sh_source_symlink"
PATH="$SHIM34B:$PATH" run_install --mode skills-only --target-dir "$T34B"
RC34B=$RUN_RC; OUT34B="$RUN_OUT"
rm -f "$REPO_COPY/skills/injected_link.md"
if [[ $RC34A -ne 0 && "$OUT34A" == *"Source tree changed after preflight"* && ! -e "$T34A" && \
      $RC34B -ne 0 && "$OUT34B" == *"Symlink file in source tree"* && ! -e "$T34B" ]]; then
  pass "SH-SOURCE-PARITY: Extra file and symlinked source entry after preflight fail closed"
else
  fail "SH-SOURCE-PARITY: Extra file and symlinked source entry" "rc34a=$RC34A rc34b=$RC34B"
fi

# SH-CLEANUP-FAIL: Staging backup cleanup failure is reported rather than hidden (DEFECT-01)
T35="$TMP_ROOT/sh_cleanup_fail"
run_install --mode skills-only --target-dir "$T35"
SK35="$T35/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_CLEANUP\n' > "$SK35"
ORIG35_HASH="$(portable_sha256 "$SK35")"
UNREL35="$T35/skills/custom-keep/SKILL.md"
mkdir -p "$(dirname "$UNREL35")"
printf 'KEEP_UNRELATED_SH\n' > "$UNREL35"
UNREL35_HASH="$(portable_sha256 "$UNREL35")"
SHIM35="$TMP_ROOT/shim35"
mkdir -p "$SHIM35"
REAL_RM="$(command -v rm)"
export REAL_CP REAL_RM
cat > "$SHIM35/cp" <<'EOF'
#!/usr/bin/env bash
dest="${!#}"
if [[ "$dest" == *".bak."*".tmp."* ]]; then
  printf 'PARTIAL_SH_CLEANUP_FAIL' > "$dest"
  echo "Simulated partial backup cp failure" >&2
  exit 1
fi
exec "$REAL_CP" "$@"
EOF
cat > "$SHIM35/rm" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *".bak."*".tmp."* ]]; then
  echo "Simulated rm permission failure" >&2
  exit 1
fi
exec "$REAL_RM" "$@"
EOF
chmod +x "$SHIM35/cp" "$SHIM35/rm"
PATH="$SHIM35:$PATH" run_install --mode skills-only --target-dir "$T35" --yes
STG35="$(find "$T35/skills/windows-python-powershell-env" -name 'SKILL.md.bak.*.tmp.*' | head -n1)"
RB35="$(printf '%s\n' "$RUN_OUT" | grep -E "^rm -f " || true)"
RB35_CNT="$(printf '%s\n' "$RB35" | sed '/^$/d' | wc -l)"
STG35_CONTENT=""
[[ -n "$STG35" && -f "$STG35" ]] && STG35_CONTENT="$(cat "$STG35")"
[[ -n "$RB35" ]] && eval "$RB35"
BAK35_AFTER="$(find "$T35/skills/windows-python-powershell-env" -name 'SKILL.md.bak*' | wc -l)"
if [[ $RUN_RC -ne 0 && "$STG35_CONTENT" == "PARTIAL_SH_CLEANUP_FAIL" && \
      "$RUN_OUT" != *"CLEANED_STAGING_BACKUP"* && "$RUN_OUT" == *"FAILED CLEANUP_STAGING_BACKUP"* && \
      "$RUN_OUT" == *"FAILED BACKUP_CREATE"* && "$RB35_CNT" -eq 1 && "$BAK35_AFTER" -eq 0 && \
      "$(portable_sha256 "$SK35")" == "$ORIG35_HASH" && "$(portable_sha256 "$UNREL35")" == "$UNREL35_HASH" ]]; then
  pass "SH-CLEANUP-FAIL: Failed staging backup cleanup preserves file, reports FAILED CLEANUP_STAGING_BACKUP, and emits recovery"
else
  fail "SH-CLEANUP-FAIL: Failed staging backup cleanup" "rc=$RUN_RC stg=$STG35 rb_cnt=$RB35_CNT after=$BAK35_AFTER"
fi

# SH-PARTIAL-NEW-STAGE: Partial new-file staging failure tracks .tmp artifact without polluting destination
SHIM36="$TMP_ROOT/shim36"
mkdir -p "$SHIM36"
cat > "$SHIM36/cp" <<'EOF'
#!/usr/bin/env bash
dest="${!#}"
if [[ "$dest" == *".tmp."* ]]; then
  printf 'PARTIAL_SH_NEW_STAGE' > "$dest"
  echo "Simulated partial staged new-file write" >&2
  exit 1
fi
exec "$REAL_CP" "$@"
EOF
chmod +x "$SHIM36/cp"
T36="$TMP_ROOT/sh_partial_new_stage"
mkdir -p "$T36/skills/keep-unknown"
printf 'KEEP_T36\n' > "$T36/skills/keep-unknown/SKILL.md"
KEEP36_HASH="$(portable_sha256 "$T36/skills/keep-unknown/SKILL.md")"
PATH="$SHIM36:$PATH" run_install --mode skills-only --target-dir "$T36"
TMP36="$(find "$T36" -name '*.tmp.*' | head -n1)"
DEST36_COUNT="$(find "$T36" -name 'SKILL.md' ! -path '*/keep-unknown/*' | wc -l)"
RB36="$(printf '%s\n' "$RUN_OUT" | grep -E "^rm -f " || true)"
RB36_CNT="$(printf '%s\n' "$RB36" | sed '/^$/d' | wc -l)"
[[ -n "$RB36" ]] && eval "$RB36"
LEFT36="$(find "$T36" -type f ! -path '*/keep-unknown/*' | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"FAILED STAGE_COPY"* && -n "$TMP36" && "$DEST36_COUNT" -eq 0 && "$RB36_CNT" -eq 1 && "$LEFT36" -eq 0 && "$(portable_sha256 "$T36/skills/keep-unknown/SKILL.md")" == "$KEEP36_HASH" ]]; then
  pass "SH-PARTIAL-NEW-STAGE: Partial staged new-file write tracked cleanly without touching final destination"
else
  fail "SH-PARTIAL-NEW-STAGE: Partial staged new-file write" "rc=$RUN_RC dest=$DEST36_COUNT rb=$RB36_CNT left=$LEFT36"
fi

# SH-BACKUP-PROMOTE-FAIL: mv failure during backup promotion cleans staging backup & leaves dest intact
T37="$TMP_ROOT/sh_bak_promote_fail"
run_install --mode skills-only --target-dir "$T37"
SK37="$T37/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_PROMOTE\n' > "$SK37"
ORIG37_HASH="$(portable_sha256 "$SK37")"
SHIM37="$TMP_ROOT/shim37"
mkdir -p "$SHIM37"
REAL_MV="$(command -v mv)"
export REAL_MV
cat > "$SHIM37/mv" <<'EOF'
#!/usr/bin/env bash
src="$1"
if [[ "$src" == *".bak."*".tmp."* ]]; then
  echo "Simulated mv promotion failure" >&2
  exit 1
fi
exec "$REAL_MV" "$@"
EOF
chmod +x "$SHIM37/mv"
PATH="$SHIM37:$PATH" run_install --mode skills-only --target-dir "$T37" --yes
BAK37_COUNT="$(find "$T37/skills/windows-python-powershell-env" -name 'SKILL.md.bak*' | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"FAILED BACKUP_CREATE"* && "$RUN_OUT" == *"CLEANED_STAGING_BACKUP"* && "$BAK37_COUNT" -eq 0 && "$(portable_sha256 "$SK37")" == "$ORIG37_HASH" ]]; then
  pass "SH-BACKUP-PROMOTE-FAIL: Backup promotion failure cleans staging backup and preserves destination"
else
  fail "SH-BACKUP-PROMOTE-FAIL: Backup promotion failure" "rc=$RUN_RC baks=$BAK37_COUNT"
fi

# SH-CLEANUP-SILENT-FAIL: rm exiting 0 while leaving file is still caught and registered for recovery
T38="$TMP_ROOT/sh_cleanup_silent"
run_install --mode skills-only --target-dir "$T38"
SK38="$T38/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_SILENT\n' > "$SK38"
ORIG38_HASH="$(portable_sha256 "$SK38")"
SHIM38="$TMP_ROOT/shim38"
mkdir -p "$SHIM38"
cat > "$SHIM38/cp" <<'EOF'
#!/usr/bin/env bash
dest="${!#}"
if [[ "$dest" == *".bak."*".tmp."* ]]; then
  printf 'PARTIAL_SILENT_RM' > "$dest"
  echo "Simulated partial backup cp failure" >&2
  exit 1
fi
exec "$REAL_CP" "$@"
EOF
cat > "$SHIM38/rm" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *".bak."*".tmp."* ]]; then
  exit 0
fi
exec "$REAL_RM" "$@"
EOF
chmod +x "$SHIM38/cp" "$SHIM38/rm"
PATH="$SHIM38:$PATH" run_install --mode skills-only --target-dir "$T38" --yes
STG38="$(find "$T38/skills/windows-python-powershell-env" -name 'SKILL.md.bak.*.tmp.*' | head -n1)"
STG38_CONTENT=""
[[ -n "$STG38" && -f "$STG38" ]] && STG38_CONTENT="$(cat "$STG38")"
RB38="$(printf '%s\n' "$RUN_OUT" | grep -E "^rm -f " || true)"
RB38_CNT="$(printf '%s\n' "$RB38" | sed '/^$/d' | wc -l)"
[[ -n "$RB38" ]] && eval "$RB38"
BAK38_AFTER="$(find "$T38/skills/windows-python-powershell-env" -name 'SKILL.md.bak*' | wc -l)"
if [[ $RUN_RC -ne 0 && "$STG38_CONTENT" == "PARTIAL_SILENT_RM" && "$RUN_OUT" != *"CLEANED_STAGING_BACKUP"* && "$RUN_OUT" == *"FAILED CLEANUP_STAGING_BACKUP"* && "$RB38_CNT" -eq 1 && "$BAK38_AFTER" -eq 0 && "$(portable_sha256 "$SK38")" == "$ORIG38_HASH" ]]; then
  pass "SH-CLEANUP-SILENT-FAIL: Silent rm exit-0 no-op detected via post-delete check and emitted in recovery"
else
  fail "SH-CLEANUP-SILENT-FAIL: Silent rm no-op" "rc=$RUN_RC rb=$RB38_CNT after=$BAK38_AFTER"
fi

# SH-MID-BACKUP-COLLISION: Backup destination appearing during staging triggers cleanup & preserves existing backup
T39="$TMP_ROOT/sh_mid_collision"
run_install --mode skills-only --target-dir "$T39"
SK39="$T39/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_COLLISION\n' > "$SK39"
ORIG39_HASH="$(portable_sha256 "$SK39")"
SHIM39="$TMP_ROOT/shim39"
mkdir -p "$SHIM39"
if [[ -n "$REAL_SHA256SUM" ]]; then
  cat > "$SHIM39/sha256sum" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *".bak."*".tmp."* ]]; then
  bak_path="${1%.tmp.*.*}"
  printf 'PRE_EXISTING_COLLISION_BAK' > "$bak_path"
fi
exec "$REAL_SHA256SUM" "$@"
EOF
  chmod +x "$SHIM39/sha256sum"
fi
if [[ -n "$REAL_SHASUM" ]]; then
  cat > "$SHIM39/shasum" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *".bak."*".tmp."* ]]; then
  bak_path="${target%.tmp.*.*}"
  printf 'PRE_EXISTING_COLLISION_BAK' > "$bak_path"
fi
exec "$REAL_SHASUM" "$@"
EOF
  chmod +x "$SHIM39/shasum"
fi
PATH="$SHIM39:$PATH" run_install --mode skills-only --target-dir "$T39" --yes
BAK39="$(find "$T39/skills/windows-python-powershell-env" -name 'SKILL.md.bak.*' ! -name '*.tmp.*' | head -n1)"
TMP39_LEFT="$(find "$T39/skills/windows-python-powershell-env" -name '*.tmp.*' | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"FAILED BACKUP_COLLISION"* && "$RUN_OUT" == *"CLEANED_STAGING_BACKUP"* && "$TMP39_LEFT" -eq 0 && -n "$BAK39" && "$(cat "$BAK39")" == "PRE_EXISTING_COLLISION_BAK" && "$(portable_sha256 "$SK39")" == "$ORIG39_HASH" ]]; then
  pass "SH-MID-BACKUP-COLLISION: Mid-staging backup collision cleans staging file and preserves existing backup"
else
  fail "SH-MID-BACKUP-COLLISION: Mid-staging backup collision" "rc=$RUN_RC tmp_left=$TMP39_LEFT"
fi

# SH-SYMLINK-SWAP: Symlink swapped at staging path is preserved safely without deleting outside target
T40="$TMP_ROOT/sh_symlink_swap"
run_install --mode skills-only --target-dir "$T40"
SK40="$T40/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_SYMSWAP\n' > "$SK40"
ORIG40_HASH="$(portable_sha256 "$SK40")"
OUT40_TARGET="$TMP_ROOT/sh_symlink_outside.txt"
printf 'DO_NOT_DELETE_SYMSWAP\n' > "$OUT40_TARGET"
export OUT40_TARGET
SHIM40="$TMP_ROOT/shim40"
mkdir -p "$SHIM40"
if [[ -n "$REAL_SHA256SUM" ]]; then
  cat > "$SHIM40/sha256sum" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == *".bak."*".tmp."* ]]; then
  rm -f "$1"
  ln -s "$OUT40_TARGET" "$1"
  echo "0000000000000000000000000000000000000000000000000000000000000000  $1"
  exit 0
fi
exec "$REAL_SHA256SUM" "$@"
EOF
  chmod +x "$SHIM40/sha256sum"
fi
if [[ -n "$REAL_SHASUM" ]]; then
  cat > "$SHIM40/shasum" <<'EOF'
#!/usr/bin/env bash
target="${!#}"
if [[ "$target" == *".bak."*".tmp."* ]]; then
  rm -f "$target"
  ln -s "$OUT40_TARGET" "$target"
  echo "0000000000000000000000000000000000000000000000000000000000000000  $target"
  exit 0
fi
exec "$REAL_SHASUM" "$@"
EOF
  chmod +x "$SHIM40/shasum"
fi
PATH="$SHIM40:$PATH" run_install --mode skills-only --target-dir "$T40" --yes
RB40_CNT="$(printf '%s\n' "$RUN_OUT" | { grep -E "^rm -f " || true; } | sed '/^$/d' | wc -l)"
STG40_LINK="$(find "$T40/skills/windows-python-powershell-env" -type l -name 'SKILL.md.bak.*.tmp.*' | head -n1)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"unsafe object preserved"* && "$RUN_OUT" != *"CLEANED_STAGING_BACKUP"* && "$RB40_CNT" -eq 0 && -L "$STG40_LINK" && "$(cat "$OUT40_TARGET")" == "DO_NOT_DELETE_SYMSWAP" && "$(portable_sha256 "$SK40")" == "$ORIG40_HASH" ]]; then
  pass "SH-SYMLINK-SWAP: Symlink swapped at staging path preserved without deletion or recovery tracking"
else
  fail "SH-SYMLINK-SWAP: Symlink swap at staging path" "rc=$RUN_RC rb=$RB40_CNT"
fi

# SH-DUP-RECOVERY: add_created_file deduplicates identical recovery entries cleanly
DUP_SH_OUT="$("${BASH:-bash}" -c '
  set -euo pipefail
  CREATED_FILES=()
  eval "$(sed -n "/^add_created_file()/,/^}/p" "'"$INSTALLER"'")"
  add_created_file "/tmp/dup_one.md"
  add_created_file "/tmp/dup_one.md"
  echo "COUNT=${#CREATED_FILES[@]}"
')"
if [[ "$DUP_SH_OUT" == "COUNT=1" ]]; then
  pass "SH-DUP-RECOVERY: add_created_file prevents duplicate recovery entries"
else
  fail "SH-DUP-RECOVERY: Duplicate recovery suppression" "out=$DUP_SH_OUT"
fi

# SH-STAGING-FILE-COLLISION: Non-exclusive pre-existing staging file rejected safely without deletion
T41="$TMP_ROOT/sh_staging_file_col"
run_install --mode skills-only --target-dir "$T41"
SK41="$T41/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_STG_FILE_COL\n' > "$SK41"
ORIG41_HASH="$(portable_sha256 "$SK41")"
REAL_MKTEMP="$(command -v mktemp)"
export REAL_MKTEMP
SHIM41="$TMP_ROOT/shim41"
mkdir -p "$SHIM41"
cat > "$SHIM41/mktemp" <<'EOF'
#!/usr/bin/env bash
tmpl="$1"
if [[ "$tmpl" == *".bak."*".tmp."* ]]; then
  fake="${tmpl%XXXXXX}COLLID"
  printf 'PRE_EXISTING_STAGING_OBJ' > "$fake"
  printf '%s\n' "$fake"
  exit 0
fi
exec "$REAL_MKTEMP" "$@"
EOF
chmod +x "$SHIM41/mktemp"
PATH="$SHIM41:$PATH" run_install --mode skills-only --target-dir "$T41" --yes
STG41="$(find "$T41/skills/windows-python-powershell-env" -name '*.COLLID' | head -n1)"
RB41_CNT="$(printf '%s\n' "$RUN_OUT" | { grep -E "^rm -f " || true; } | sed '/^$/d' | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"FAILED BACKUP_COLLISION"* && -n "$STG41" && "$(cat "$STG41")" == "PRE_EXISTING_STAGING_OBJ" && "$RB41_CNT" -eq 0 && "$(portable_sha256 "$SK41")" == "$ORIG41_HASH" ]]; then
  pass "SH-STAGING-FILE-COLLISION: Non-empty staging file collision rejected without overwrite or deletion"
else
  fail "SH-STAGING-FILE-COLLISION: Non-empty staging collision" "rc=$RUN_RC rb=$RB41_CNT"
fi

# SH-STAGING-SYMLINK-COLLISION: Existing symlink returned at staging path rejected safely without following
T42="$TMP_ROOT/sh_staging_sym_col"
run_install --mode skills-only --target-dir "$T42"
SK42="$T42/skills/windows-python-powershell-env/SKILL.md"
printf 'ORIG_SH_STG_SYM_COL\n' > "$SK42"
ORIG42_HASH="$(portable_sha256 "$SK42")"
OUT42="$TMP_ROOT/sh_stg_sym_outside.txt"
printf 'OUTSIDE_SYM_COLLISION_KEEP\n' > "$OUT42"
export OUT42
SHIM42="$TMP_ROOT/shim42"
mkdir -p "$SHIM42"
cat > "$SHIM42/mktemp" <<'EOF'
#!/usr/bin/env bash
tmpl="$1"
if [[ "$tmpl" == *".bak."*".tmp."* ]]; then
  fake="${tmpl%XXXXXX}SYMCOL"
  ln -s "$OUT42" "$fake"
  printf '%s\n' "$fake"
  exit 0
fi
exec "$REAL_MKTEMP" "$@"
EOF
chmod +x "$SHIM42/mktemp"
PATH="$SHIM42:$PATH" run_install --mode skills-only --target-dir "$T42" --yes
STG42="$(find "$T42/skills/windows-python-powershell-env" -type l -name '*.SYMCOL' | head -n1)"
RB42_CNT="$(printf '%s\n' "$RUN_OUT" | { grep -E "^rm -f " || true; } | sed '/^$/d' | wc -l)"
if [[ $RUN_RC -ne 0 && "$RUN_OUT" == *"FAILED BACKUP_COLLISION"* && -L "$STG42" && "$(cat "$OUT42")" == "OUTSIDE_SYM_COLLISION_KEEP" && "$RB42_CNT" -eq 0 && "$(portable_sha256 "$SK42")" == "$ORIG42_HASH" ]]; then
  pass "SH-STAGING-SYMLINK-COLLISION: Staging symlink collision rejected safely without modifying target or outside file"
else
  fail "SH-STAGING-SYMLINK-COLLISION: Staging symlink collision" "rc=$RUN_RC rb=$RB42_CNT"
fi

echo ""
echo "POSIX_INSTALLER_TEST_SUMMARY: passed=$PASSED failed=$FAILED skipped=$SKIPPED"
[[ $FAILED -eq 0 ]]
