#!/usr/bin/env bash
set -euo pipefail

binary=${1:-./humbleblood}
if [[ ! -x "$binary" ]]; then
  echo "auth lifecycle test needs an executable binary: $binary" >&2
  exit 2
fi

tmp=$(mktemp -d "$HOME/.humbleblood-auth-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
xdg="$tmp/xdg"
config="$tmp/config.toml"
input="$tmp/input"
expected="$tmp/expected"
output="$tmp/output"
error="$tmp/error"
credential="$xdg/humbleblood/credentials/session.cookie"

write_config() {
  local storage=$1
  local live=$2
  cat > "$config" <<EOF
[archive]
path = "$tmp/archive"
formats = ["pdf", "epub", "cbz"]

[auth]
storage = "$storage"
allow_file_fallback = false

[network]
live_enabled = $live
request_interval_seconds = 10
timeout_seconds = 60

[download]
concurrency = 1
resume = true
verify = true
EOF
  chmod 600 "$config"
}

assert_no_canary() {
  local text=$1
  if [[ "$text" == *synthetic-auth-lifecycle-canary* || "$text" == *synthetic-auth-update-canary* ]]; then
    echo "credential canary appeared in command output" >&2
    exit 1
  fi
}

write_config file false
printf '%s' 'ory_session_stoiccohens510ht9xek=synthetic-auth-lifecycle-canary' > "$expected"
chmod 600 "$expected"
printf '%s\n' 'ory_session_test=synthetic-auth-lifecycle-canary' > "$input"
chmod 600 "$input"

out=$(HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" auth status)
assert_no_canary "$out"
[[ "$out" == *"Credential backend: file; stored: no."* ]]

pty_input="$tmp/pty-input"
mkfifo "$pty_input"
script -q -e -c "HOME=\"$tmp\" XDG_CONFIG_HOME=\"$xdg\" $binary --config \"$config\" auth login" /dev/null < "$pty_input" >"$output" 2>&1 &
pty_pid=$!
exec 3>"$pty_input"
tries=0
while ! grep -q 'Humble session cookie' "$output"; do
  sleep 0.01
  tries=$((tries + 1))
  if [[ $tries -gt 1000 ]]; then
    exec 3>&-
    wait "$pty_pid" || true
    echo "hidden credential prompt did not appear" >&2
    exit 1
  fi
done
printf '%s\n' 'synthetic-auth-lifecycle-canary' >&3
exec 3>&-
wait "$pty_pid"
out=$(cat "$output")
assert_no_canary "$out"
[[ -f "$credential" ]] || { echo "credential file missing after login" >&2; exit 1; }
dir_mode=$(stat -c '%a' "$(dirname "$credential")")
file_mode=$(stat -c '%a' "$credential")
[[ "$dir_mode" == 700 ]] || { echo "unexpected credential directory mode: $dir_mode" >&2; exit 1; }
[[ "$file_mode" == 600 ]] || { echo "unexpected credential mode: $file_mode" >&2; exit 1; }
cmp -s "$credential" "$expected"

out=$(HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" --json auth status)
assert_no_canary "$out"
[[ "$out" == *'"backend":"file"'* && "$out" == *'"present":true'* ]]

printf '%s' 'ory_session_test=synthetic-auth-update-canary' > "$expected"
printf '%s\n' 'ory_session_test=synthetic-auth-update-canary' > "$input"
out=$(HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" auth update < "$input")
assert_no_canary "$out"
cmp -s "$credential" "$expected"

printf '%s\n%s\n' 'ory_session_test=synthetic-auth-update-canary' 'second=value' > "$input"
set +e
HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" auth update < "$input" >"$output" 2>"$error"
status=$?
set -e
[[ $status == 2 ]]
assert_no_canary "$(cat "$output" "$error")"
cmp -s "$credential" "$expected"

out=$(HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" auth logout)
assert_no_canary "$out"
[[ ! -e "$credential" ]]
HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" auth logout >/dev/null

write_config keyring false
set +e
HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" auth login </dev/null >"$output" 2>"$error"
status=$?
set -e
[[ $status == 1 ]]
grep -q 'credential backend unavailable' "$error"
assert_no_canary "$(cat "$output" "$error")"

write_config session false
out=$(HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" auth status)
[[ "$out" == *"Credential backend: session; stored: no."* ]]

write_config file false
set +e
HOME="$tmp" XDG_CONFIG_HOME="$xdg" "$binary" --config "$config" auth test >"$output" 2>"$error"
status=$?
set -e
[[ $status == 4 ]]
grep -q 'no network request was made' "$error"
assert_no_canary "$(cat "$output" "$error")"

echo "auth lifecycle passed: offline file login/update/status/logout, invalid input preservation, unavailable keyring, session status, and blocked auth test"
