#!/usr/bin/env bash
# Compiler-free smoke test for the packaged binary: extract the release archive and run
# the offline CLI with a minimal PATH that contains only curl and md5sum. No Blood
# toolchain is visible to the process.
set -eu

root="$(cd "$(dirname "$0")/.." && pwd)"
archive="${1:-${root}/dist/humbleblood-0.1.0-linux-x86_64.tar.gz}"
[ -f "$archive" ] || { echo "archive not found: $archive" >&2; exit 2; }

auth_home="$(mktemp -d "$HOME/.humbleblood-smoke-auth.XXXXXX")"
work="$(mktemp -d)"
trap 'rm -rf -- "$work" "$auth_home"' EXIT
tar -xzf "$archive" -C "$work"
pkg="$(find "$work" -maxdepth 1 -mindepth 1 -type d -name 'humbleblood-*' | head -n1)"
[ -x "$pkg/humbleblood" ] || { echo "packaged binary missing" >&2; exit 1; }

# The runtime dependencies the application spawns; nothing else may be on PATH.
mkdir -p "$work/bin"
for dep in curl md5sum; do
    dep_path="$(command -v "$dep")" || { echo "runtime dependency missing: $dep" >&2; exit 2; }
    ln -s "$dep_path" "$work/bin/$dep"
done
if PATH="$work/bin" command -v blood >/dev/null 2>&1; then
    echo "blood toolchain must not be visible during the smoke test" >&2
    exit 1
fi

run() {
    env -i HOME="$work/home" PATH="$work/bin" "$pkg/humbleblood" "$@"
}

mkdir -p "$work/home"
run --config "$work/home/config.toml" --archive "$work/home/archive" init
run --config "$work/home/config.toml" --archive "$work/home/archive" backup --dry-run
run --config "$work/home/config.toml" --archive "$work/home/archive" status
run --config "$work/home/config.toml" --archive "$work/home/archive" library list >/dev/null
run --config "$work/home/config.toml" --archive "$work/home/archive" library status >/dev/null
run --config "$work/home/config.toml" --archive "$work/home/archive" library show missing-id >/dev/null

HOME="$auth_home" bash "$root/scripts/auth-lifecycle-test.sh" "$pkg/humbleblood"
# Synthetic import, verification, and sanitized export round trip.
printf 'PK\003\004compiler-free smoke epub payload' > "$work/home/smoke.epub"
run --config "$work/home/config.toml" --archive "$work/home/archive" import "$work/home/smoke.epub"
run --config "$work/home/config.toml" --archive "$work/home/archive" verify
run --config "$work/home/config.toml" --archive "$work/home/archive" export --format csv > "$work/home/inventory.csv"
grep -q "smoke--" "$work/home/inventory.csv" || { echo "export did not contain the imported book" >&2; exit 1; }
case "$(cat "$work/home/inventory.csv")" in
    *"$work"*) { echo "export leaked an absolute path" >&2; exit 1; } ;;
esac

# Documented exit codes: help succeeds, invalid input is 2, live access stays disabled (4).
expect_code() {
    want="$1"
    shift
    set +e
    env -i HOME="$work/home" PATH="$work/bin" "$pkg/humbleblood" "$@" >/dev/null 2>&1
    got=$?
    set -e
    [ "$got" = "$want" ] || { echo "expected exit ${want} from humbleblood $*, got ${got}" >&2; exit 1; }
}
expect_code 0 --help
expect_code 2 --config "$work/home/config.toml" --archive "$work/home/archive" export --format xml
expect_code 2 --config "$work/home/config.toml" --archive "$work/home/archive" backup --dry-run --format exe
expect_code 4 --config "$work/home/config.toml" --archive "$work/home/archive" backup
expect_code 4 --config "$work/home/config.toml" --archive "$work/home/archive" library sync
expect_code 0 --config "$work/home/config.toml" --archive "$work/home/archive" library sync --dry-run
run --config "$work/home/config.toml" --archive "$work/home/archive" --json library sync --dry-run > "$work/home/sync-dry-run.json"
grep -q '"network_attempted":false' "$work/home/sync-dry-run.json" || { echo "sync dry-run attempted network or omitted its safety state" >&2; exit 1; }
grep -q '"catalog_changed":false' "$work/home/sync-dry-run.json" || { echo "sync dry-run changed the catalog" >&2; exit 1; }
expect_code 0 --config "$work/home/config.toml" --archive "$work/home/archive" doctor
expect_code 0 --config "$work/home/config.toml" --archive "$work/home/archive" library search smoke
expect_code 2 --config "$work/home/config.toml" --archive "$work/home/archive" download plan unknown-id
expect_code 0 --config "$work/home/config.toml" --archive "$work/home/archive" download status

echo "compiler-free smoke passed"
