#!/usr/bin/env bash
set -u

ROOT="$PWD"
EVIDENCE="$ROOT/evidence"
WORK="${RUNNER_TEMP:-$ROOT/work}"
PREFIX="$WORK/rattle-prefix"
ISOLATED_HOME="$WORK/rattle-home"
INSTALLER="$WORK/rattle-install"
EXPECTED_INSTALLER_SHA256="b51f8b3b711352f59491229710b8d11387a870c81abe3f19713acdd96af0ed24"
TAG="1.0.0-alpha.2"

mkdir -p "$EVIDENCE" "$WORK" "$PREFIX" "$ISOLATED_HOME"
: > "$EVIDENCE/commands.log"

record() {
  local name="$1"
  shift
  local start end code
  start=$(date +%s)
  printf '\n$ %s\n' "$*" | tee -a "$EVIDENCE/commands.log"
  "$@" > "$EVIDENCE/$name.log" 2>&1
  code=$?
  end=$(date +%s)
  printf '%s exit=%s duration_seconds=%s\n' "$name" "$code" "$((end-start))" | tee -a "$EVIDENCE/commands.log"
  cat "$EVIDENCE/$name.log"
  return "$code"
}

{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "uname=$(uname -a)"
  grep '^PRETTY_NAME=' /etc/os-release || true
  echo "arch=$(uname -m)"
  grep -m1 'model name' /proc/cpuinfo || true
  if grep -qw avx2 /proc/cpuinfo; then echo "avx2=yes"; else echo "avx2=no"; fi
  echo "cpus=$(nproc)"
  free -h
  df -h
  for cmd in git gh curl jq tar gzip sha256sum gcc bazel bazelisk node npm python3; do
    printf '%s=' "$cmd"
    command -v "$cmd" || echo missing
  done
  git --version || true
  gh --version | head -1 || true
  node --version || true
  python3 --version || true
  gcc --version | head -1 || true
  bazel --version 2>/dev/null | head -1 || true
} > "$EVIDENCE/environment.txt" 2>&1
cat "$EVIDENCE/environment.txt"

record installer-download curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 https://ever-guild.github.io/rattle/install -o "$INSTALLER" || exit 10
sha256sum "$INSTALLER" | tee "$EVIDENCE/installer.sha256"
actual=$(sha256sum "$INSTALLER" | awk '{print $1}')
if [ "$actual" != "$EXPECTED_INSTALLER_SHA256" ]; then
  echo "Installer hash changed. Expected $EXPECTED_INSTALLER_SHA256, got $actual" | tee "$EVIDENCE/installer-hash-mismatch.txt"
  exit 11
fi

export HOME="$ISOLATED_HOME"
export RATTLE_PREFIX="$PREFIX"
record install bash "$INSTALLER" --tag "$TAG" --prefix "$PREFIX"
install_code=$?
echo "install_exit=$install_code" | tee "$EVIDENCE/install-exit.txt"
if [ "$install_code" -ne 0 ]; then
  exit "$install_code"
fi

export PATH="$PREFIX/bin:$PATH"
record rattle-help rattle --help || true
record rattle-tolk-help rattle-tolk --help || true

SOURCE="$PREFIX/share/rattle/$TAG/source"
echo "source=$SOURCE" | tee "$EVIDENCE/source-path.txt"
find "$SOURCE" -maxdepth 2 -type d | sort > "$EVIDENCE/source-dirs.txt" || true
find "$SOURCE" -maxdepth 3 -type f \( -iname 'README*' -o -iname '*.md' \) | sort > "$EVIDENCE/source-docs.txt" || true
grep -RIl --exclude-dir=.git -E 'EVAA|evaa|net.only|reconciliation' "$SOURCE" 2>/dev/null | head -200 > "$EVIDENCE/evaa-files.txt" || true
cat "$EVIDENCE/source-dirs.txt"
cat "$EVIDENCE/source-docs.txt"
cat "$EVIDENCE/evaa-files.txt"

# Print the public docs most likely to name the starter and Tolk commands.
for file in \
  "$SOURCE/README.md" \
  "$SOURCE/docs/index.md" \
  "$SOURCE/tools/tolk/README.md" \
  "$SOURCE/tools/tolk/ACCEPTANCE.md"; do
  if [ -f "$file" ]; then
    echo "===== $file ====="
    sed -n '1,260p' "$file"
  fi
done > "$EVIDENCE/public-docs.txt" 2>&1
cat "$EVIDENCE/public-docs.txt"

{
  echo "=== DISCOVERY START ==="
  echo "--- top level ---"
  find "$SOURCE" -maxdepth 2 -mindepth 1 | sort | head -200
  echo "--- tolk tool files ---"
  find "$SOURCE/tools/tolk" -maxdepth 3 -type f 2>/dev/null | sort | head -200
  echo "--- example and starter paths ---"
  find "$SOURCE" -maxdepth 4 \( -iname '*starter*' -o -iname '*example*' -o -iname '*evaa*' \) | sort | head -200
  echo "--- documented commands ---"
  grep -RIn --exclude-dir=.git -E 'rattle-tolk|bazel (run|build|test)|starter|EVAA|replay|negative' \
    "$SOURCE/README.md" "$SOURCE/docs" "$SOURCE/tools/tolk" 2>/dev/null | head -300
  echo "=== DISCOVERY END ==="
} > "$EVIDENCE/discovery.txt" 2>&1
cat "$EVIDENCE/discovery.txt"

{
  echo "=== EXECUTION START ==="
  echo "--- quickstart context ---"
  sed -n '60,125p' "$SOURCE/docs/index.md" || true
  echo "--- starter files ---"
  find "$SOURCE/rattle/tests/outside" -maxdepth 3 -type f 2>/dev/null | sort | head -100
} > "$EVIDENCE/execution-context.txt" 2>&1
cat "$EVIDENCE/execution-context.txt"

STARTER="$SOURCE/rattle/tests/outside"
if [ -d "$STARTER" ]; then
  (cd "$STARTER" && record starter-build bazel build //:program)
  starter_build_code=$?
  (cd "$STARTER" && record starter-run bazel run //:program)
  starter_run_code=$?
else
  starter_build_code=127
  starter_run_code=127
  echo "Starter directory missing: $STARTER" | tee "$EVIDENCE/starter-missing.txt"
fi
echo "starter_build_exit=$starter_build_code starter_run_exit=$starter_run_code" | tee "$EVIDENCE/starter-exits.txt"

EVAA_PARENT="$WORK/evaa-work"
mkdir -p "$EVAA_PARENT"
(cd "$EVAA_PARENT" && record evaa-new rattle-tolk new evaa-lab --template evaa)
evaa_new_code=$?
EVAA_LAB="$EVAA_PARENT/evaa-lab"
if [ -d "$EVAA_LAB" ]; then
  (cd "$EVAA_LAB" && record evaa-check rattle-tolk check --json)
  evaa_check_code=$?
  (cd "$EVAA_LAB" && record evaa-replay rattle-tolk replay .rattle-tolk/runs/latest/bundle.json --case positions --json)
  evaa_replay_code=$?
  {
    echo "--- evaa-lab files ---"
    find "$EVAA_LAB" -maxdepth 4 -type f | sort | head -200
    echo "--- reconciliation references ---"
    grep -RIn -E '253|254|255|supplied|borrowed|net|reconcil|position' "$EVAA_LAB" 2>/dev/null | head -300
  } > "$EVIDENCE/evaa-discovery.txt" 2>&1
  cat "$EVIDENCE/evaa-discovery.txt"
  {
    for file in README.md rattle-tolk.json Acton.toml reference/positions.tolk.in contracts/Reconciliation.tolk; do
      if [ -f "$EVAA_LAB/$file" ]; then
        echo "===== evaa-lab/$file ====="
        sed -n '1,220p' "$EVAA_LAB/$file"
      fi
    done
  } > "$EVIDENCE/evaa-lab-context.txt" 2>&1
  cat "$EVIDENCE/evaa-lab-context.txt"
else
  evaa_check_code=127
  evaa_replay_code=127
  echo "EVAA lab missing: $EVAA_LAB" | tee "$EVIDENCE/evaa-missing.txt"
fi
echo "evaa_new_exit=$evaa_new_code evaa_check_exit=$evaa_check_code evaa_replay_exit=$evaa_replay_code" | tee "$EVIDENCE/evaa-exits.txt"

negative_check_code=127
negative_replay_code=127
restored_check_code=127
restored_replay_code=127
saved_failure_replay_code=127
if [ -d "$EVAA_LAB" ]; then
  NEGATIVE_LAB="$WORK/evaa-net-only"
  rm -rf "$NEGATIVE_LAB"
  cp -R "$EVAA_LAB" "$NEGATIVE_LAB"
  rm -rf "$NEGATIVE_LAB/.rattle-tolk"
  cp "$NEGATIVE_LAB/contracts/Reconciliation.tolk" "$EVIDENCE/Reconciliation.original.tolk"
  perl -0pi -e 's/m\.supplied == m\.poolSupply && m\.borrowed == m\.poolBorrow/m.supplied - m.borrowed == m.poolSupply - m.poolBorrow/' "$NEGATIVE_LAB/contracts/Reconciliation.tolk"
  grep -n 'consistent =' "$NEGATIVE_LAB/contracts/Reconciliation.tolk" | tee "$EVIDENCE/negative-rule.txt"
  (cd "$NEGATIVE_LAB" && record negative-check rattle-tolk check --json)
  negative_check_code=$?
  cp "$NEGATIVE_LAB/.rattle-tolk/runs/latest/bundle.json" "$EVIDENCE/negative-bundle.json" 2>/dev/null || true
  (cd "$NEGATIVE_LAB" && record negative-replay rattle-tolk replay .rattle-tolk/runs/latest/bundle.json --case positions --json)
  negative_replay_code=$?
  cp "$EVIDENCE/Reconciliation.original.tolk" "$NEGATIVE_LAB/contracts/Reconciliation.tolk"
  grep -n 'consistent =' "$NEGATIVE_LAB/contracts/Reconciliation.tolk" | tee "$EVIDENCE/restored-rule.txt"
  (cd "$NEGATIVE_LAB" && record restored-check rattle-tolk check --json)
  restored_check_code=$?
  (cd "$NEGATIVE_LAB" && record restored-replay rattle-tolk replay .rattle-tolk/runs/latest/bundle.json --case positions --json)
  restored_replay_code=$?
  (cd "$NEGATIVE_LAB" && record saved-failure-replay rattle-tolk replay "$EVIDENCE/negative-bundle.json" --case positions --json)
  saved_failure_replay_code=$?
fi
echo "negative_check_exit=$negative_check_code negative_replay_exit=$negative_replay_code restored_check_exit=$restored_check_code restored_replay_exit=$restored_replay_code saved_failure_replay_exit=$saved_failure_replay_code" | tee "$EVIDENCE/negative-exits.txt"

record rattle-tolk-new-help rattle-tolk new --help || true
EVAA_COPY="$WORK/evaa-copy"
rm -rf "$EVAA_COPY"
cp -R "$SOURCE/tools/tolk/research/evaa" "$EVAA_COPY" 2>"$EVIDENCE/evaa-copy.log" || true
if [ -d "$EVAA_COPY" ]; then
  (cd "$EVAA_COPY" && record evaa-copy-check rattle-tolk check --json)
  evaa_copy_check_code=$?
  (cd "$EVAA_COPY" && record evaa-copy-replay rattle-tolk replay .rattle-tolk/runs/latest/bundle.json --case positions --json)
  evaa_copy_replay_code=$?
  {
    echo "--- evaa-copy files ---"
    find "$EVAA_COPY" -maxdepth 4 -type f | sort | head -200
    echo "--- evaa-copy reconciliation references ---"
    grep -RIn -E '253|254|255|supplied|borrowed|net|reconcil|position' "$EVAA_COPY" 2>/dev/null | head -300
  } > "$EVIDENCE/evaa-copy-discovery.txt" 2>&1
  cat "$EVIDENCE/evaa-copy-discovery.txt"
else
  evaa_copy_check_code=127
  evaa_copy_replay_code=127
fi
echo "evaa_copy_check_exit=$evaa_copy_check_code evaa_copy_replay_exit=$evaa_copy_replay_code" | tee "$EVIDENCE/evaa-copy-exits.txt"
echo "=== EXECUTION END ==="

{
  echo "## Rattle alpha.2 reproduction"
  echo ""
  echo "- Install exit: $install_code"
  echo "- Runner CPUs: $(nproc)"
  echo "- Memory: $(free -h | awk '/^Mem:/ {print $2 " total, " $7 " available"}')"
  echo "- Bazel: $(bazel --version 2>/dev/null | head -1 || echo missing)"
  echo "- Prefix size: $(du -sh "$PREFIX" 2>/dev/null | awk '{print $1}')"
  echo "- Starter build exit: ${starter_build_code:-not run}"
  echo "- Starter run exit: ${starter_run_code:-not run}"
  echo "- EVAA new exit: ${evaa_new_code:-not run}"
  echo "- EVAA check exit: ${evaa_check_code:-not run}"
  echo "- EVAA replay exit: ${evaa_replay_code:-not run}"
  echo "- EVAA copy check exit: ${evaa_copy_check_code:-not run}"
  echo "- EVAA copy replay exit: ${evaa_copy_replay_code:-not run}"
  echo "- Negative check exit: ${negative_check_code:-not run}"
  echo "- Negative replay exit: ${negative_replay_code:-not run}"
  echo "- Restored check exit: ${restored_check_code:-not run}"
  echo "- Restored replay exit: ${restored_replay_code:-not run}"
  echo "- Saved failure replay exit: ${saved_failure_replay_code:-not run}"
  echo ""
  echo "### Parsed EVAA results"
  echo '```'
  for name in evaa-check evaa-replay negative-check negative-replay restored-check restored-replay saved-failure-replay evaa-copy-check evaa-copy-replay; do
    echo "$name:"
    jq -c '{command,status,modelProof,tolkEquivalence,caseId,reproduced,cases,mismatches,diagnostics,error}' "$EVIDENCE/$name.log" 2>/dev/null || cat "$EVIDENCE/$name.log" 2>/dev/null || echo "not recorded"
  done
  echo "negative-rule:"
  cat "$EVIDENCE/negative-rule.txt" 2>/dev/null || echo "not recorded"
  echo "restored-rule:"
  cat "$EVIDENCE/restored-rule.txt" 2>/dev/null || echo "not recorded"
  echo '```'
  echo ""
  echo "### Environment"
  echo '```'
  cat "$EVIDENCE/environment.txt"
  echo '```'
  echo ""
  echo "### Commands"
  echo '```'
  cat "$EVIDENCE/commands.log"
  echo '```'
} >> "${GITHUB_STEP_SUMMARY:-$EVIDENCE/summary.md}"

df -h | tee "$EVIDENCE/disk-after-install.txt"
du -sh "$PREFIX" | tee "$EVIDENCE/prefix-size.txt" || true
