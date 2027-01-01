#!/usr/bin/env bash
# Build and package humbleblood v0.1.0 for Linux x86_64 with a reproducible archive layout.
#
# The pinned Blood toolchain (see package.blood and .github/workflows/ci.yml) must already
# be installed. The archive itself is deterministic: sorted entries, fixed ownership and
# mtimes, gzip without timestamps. Bit-for-bit binary reproducibility is not claimed.
set -eu

version="0.1.0"
platform="linux-x86_64"
name="humbleblood-${version}-${platform}"
root="$(cd "$(dirname "$0")/.." && pwd)"
dist="${root}/dist"
stage="${dist}/${name}"
epoch="${SOURCE_DATE_EPOCH:-1767225600}"

cd "$root"

[ "$(uname -sm)" = "Linux x86_64" ] || { echo "packaging is supported on Linux x86_64 only" >&2; exit 2; }
for tool in blood curl md5sum sha256sum tar gzip; do
    command -v "$tool" >/dev/null || { echo "missing required tool: $tool" >&2; exit 2; }
done
blood --version | grep -q "0\.0\.30" || { echo "pinned toolchain is Blood 0.0.30, found: $(blood --version)" >&2; exit 2; }

for required in LICENSE THIRD_PARTY_NOTICES.md README.md; do
    [ -f "$required" ] || { echo "missing required release file: $required" >&2; exit 2; }
done

blood build --release -o humbleblood

rm -rf "$stage"
mkdir -p "$stage/docs"
install -m 0755 humbleblood "$stage/humbleblood"
install -m 0644 README.md LICENSE THIRD_PARTY_NOTICES.md "$stage/"
install -m 0644 docs/*.md "$stage/docs/"

# Checksums for every payload file inside the archive.
(
    cd "$stage"
    find . -type f ! -name SHA256SUMS.txt -print0 | LC_ALL=C sort -z | xargs -0 sha256sum > SHA256SUMS.txt
)

mkdir -p "$dist"
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@${epoch}" --mode='go-w' \
    -cf - -C "$dist" "$name" | gzip -n -9 > "${dist}/${name}.tar.gz"
( cd "$dist" && sha256sum "${name}.tar.gz" > SHA256SUMS.txt )

# Self-check: the archive extracts and every payload checksum verifies.
check="$(mktemp -d)"
trap 'rm -rf "$check"' EXIT
tar -xzf "${dist}/${name}.tar.gz" -C "$check"
( cd "${check}/${name}" && sha256sum -c SHA256SUMS.txt >/dev/null )
for required in humbleblood LICENSE THIRD_PARTY_NOTICES.md README.md SHA256SUMS.txt docs/architecture.md docs/operations.md docs/security.md; do
    [ -e "${check}/${name}/${required}" ] || { echo "archive is missing ${required}" >&2; exit 1; }
done

rm -f humbleblood
echo "packaged ${dist}/${name}.tar.gz"
cat "${dist}/SHA256SUMS.txt"
