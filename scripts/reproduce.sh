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

df -h | tee "$EVIDENCE/disk-after-install.txt"
du -sh "$PREFIX" | tee "$EVIDENCE/prefix-size.txt" || true
