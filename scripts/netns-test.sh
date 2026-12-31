#!/usr/bin/env bash
# Run the test suite inside a network namespace with only loopback available. Any test
# or application code that tries to reach an external host fails here instead of escaping.
set -eu

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

command -v unshare >/dev/null || { echo "unshare is required for the network-escape gate" >&2; exit 2; }

unshare -rn sh -c '
    set -eu
    command -v ip >/dev/null && ip link set lo up
    blood check
    blood lint
    # The root-mapped user namespace cannot represent real-root ownership of path
    # components such as / and /home, so the credential file-ownership tests are
    # excluded here and run in the standard suite where ownership is meaningful.
    blood test --all-reaching --skip-tag userns
'
echo "network-escape gate passed (loopback only)"
