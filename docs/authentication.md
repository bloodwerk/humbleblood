# Authentication and credential storage

Humbleblood stores credentials only when a user explicitly selects a persistent backend. `auth login` and `auth update` are offline by default and do not authenticate with Humble or change provider-side access. Their explicit `--verify` mode first verifies the in-memory candidate through the gated session-status client, then commits only an `Authenticated` result. Rejection, access denial, rate limiting, transport failure, or an unexpected response clears the candidate and leaves any previous stored credential unchanged. `auth test` uses the session-status gate, which requires live access to be enabled and the separately recorded owner authorization. Broader provider operations remain blocked until provider access is verified.

## Select a backend

The default is `keyring`, but a supported keyring adapter is not configured. Humbleblood refuses that backend and never falls back. To opt into the protected file backend, edit the config locally:

```toml
[auth]
storage = "file"
allow_file_fallback = false
```

This explicit selection stores the session cookie as plaintext. It relies on filesystem access control and is not encryption. The path is `${XDG_CONFIG_HOME:-$HOME/.config}/humbleblood/credentials/session.cookie`. The credential directory is owned by the effective user with mode `0700`. The credential and lock files must be regular files owned by that user with mode `0600` and one hard link. Reads are bounded to 4096 bytes.

The file backend uses descriptor-relative, no-follow traversal and rejects unsafe ownership, permissions, symlinks, nonregular files, and hard links. It currently accepts only ext-family filesystem magic (`0xef53`). Windows-mounted paths and other filesystems fail closed. The backend has no keyring fallback. The `package.blood` FFI declaration enables only Blood's `std.os.Libc` wrappers. No project C symbols or external FFI libraries are used.

## Commands

- `humbleblood auth status` reports only backend and presence. It does not read or print the cookie value.
- `humbleblood auth login` prompts with terminal echo disabled. When stdin is not a terminal, it accepts one bounded cookie from stdin. Auto mode accepts either the raw value or a canonical `ory_session_*=VALUE` pair. Raw values containing `=` require `--input-format raw`; use `--cookie-name ory_session_NAME` with raw mode to choose an alternate valid Ory name. `--input-format pair` requires a name/value pair. The default raw name is `ory_session_stoiccohens510ht9xek`. Use only a locally protected input source, for example `humbleblood auth login < /path/to/protected-cookie-file`. Never put the cookie in arguments, shell history, environment variables, config, a URL, or a chat message. By default the command stores without authentication. Add `--verify` to require the gated provider verification before storage.
- `humbleblood auth update` accepts the same input-format and cookie-name options as login, requires an existing file credential, then validates and atomically replaces it. Invalid or oversized input is rejected before replacement. The previous file is preserved for failures before rename. If directory sync reports an I/O failure after rename, the command returns an error even though the new entry may already be visible. Check status before retrying in that case. `--verify` keeps the previous credential unless the candidate receives an authenticated session response.
- `humbleblood auth logout` removes the local file and is idempotent. Local deletion is not guaranteed forensic erasure and does not revoke a provider-side session.
- `humbleblood auth test` uses the session-status classifier and prints only a safe status. It is rejected when `network.live_enabled` is false. If live access is explicitly enabled, owner authorization permits only the fixed session-status request; all broader provider operations remain blocked while `PROVIDER_ACCESS_VERIFIED` is false. On 2027-01-01 the owner reported that `auth login --verify` returned authenticated and stored the credential. The owner then reported that `auth test` also returned authenticated in the same configured Nushell session.
Offline login reports that syntactically valid input was stored, not that it is authenticated. Verified login reports success only after the session-status client classifies the candidate as authenticated and the file commit succeeds. Input strips exactly one terminal newline but does not trim spaces. Auto mode recognizes valid Ory name/value pairs; non-Ory recognizable pairs, full Cookie/Set-Cookie headers, multiple cookies, quotes, control bytes, embedded line breaks, empty values, and ambiguous equals-containing input are rejected without echoing input. Explicit raw mode accepts opaque cookie-octet values, including embedded equals signs. Input and canonical output are each bounded to 4096 bytes. No browser credential extraction is performed.

## Session-only and keyring behavior

`storage = "session"` does not persist a credential. `auth status` reports `present: false`; offline `auth login` and `auth update` do not pretend to store a session. Future gated operations may request a transient credential for that process only.

With `storage = "keyring"`, auth operations fail with a backend-unavailable diagnostic and explain how to opt into file storage. The host's keyring is not inspected or used. No keyring integration is claimed.

## Lifecycle and limitations

Session cookies expire and may be invalidated by the provider. Rotate them with `auth update` after local renewal. `auth logout` only deletes the local copy. Humbleblood does not automatically delete a credential after a transient network failure.

Blood's `std.crypto` is unaudited and pre-alpha. The current credential-store path does not use it. Memory clearing is best effort; the process, operating system, filesystem, swap, and backups can retain data beyond application-level zeroization.

The loopback-only network-namespace gate (`scripts/netns-test.sh`) skips the credential file-ownership tests (tagged `userns`) because a root-mapped user namespace cannot represent real-root ownership of path components such as `/` and `/home`. Those tests make no network calls and run in the standard suite.
This implementation is scoped to Linux x86_64 on NixOS WSL2 and Blood 0.0.28. Live access remains disabled by default. M5 records bounded owner authorization, and the owner reported a successful session-status check on 2027-01-01. Broad provider access is not verified, and no library, discovery, signing, or download request has been made. See `docs/security.md` for the overall security posture.

## Troubleshooting and provider drift

- `auth status` reports the selected backend and whether a credential is present. It
  does not validate provider authentication.
- A `credential backend unavailable` error for `keyring` is expected until a keyring
  backend is implemented. Select `storage = "file"` explicitly if filesystem storage is
  acceptable; there is no automatic fallback.
- Invalid, oversized, or ambiguous cookie input exits without echoing the input and
  leaves an existing credential unchanged. Use `--input-format raw` for raw values that
  contain `=`, or `pair` for a canonical cookie pair.
- A failed `--verify` login or update does not replace an existing credential. An error
  after credential rename may indicate uncertain durability; check `auth status` before
  retrying.
- Provider-facing session checks require `network.live_enabled = true` and recorded owner
  authorization. Exit code 4 means the gate or policy blocked the operation; do not retry
  around a denial.
- Session-status success verifies only the fixed session-status endpoint. It does not
  establish library, purchase, signing, or download compatibility.
- Stop on any denial, login redirect, challenge, rate limit, unexpected host, TLS
  failure, or protocol/schema mismatch. Do not bypass a changed provider format or retry
  a terminal denial. Update code and documentation only from separately authorized,
  redacted read-only evidence.
