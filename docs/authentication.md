# Authentication and credential storage

Humbleblood stores credentials only when a user explicitly selects a persistent backend. `auth login`, `auth update`, `auth status`, and `auth logout` are offline commands. They do not authenticate with Humble or change provider-side access. `auth test` remains blocked pending separate owner authorization and verified provider access, even if `network.live_enabled` is set.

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
- `humbleblood auth login` prompts with terminal echo disabled. When stdin is not a terminal, it accepts one bounded cookie from stdin. Use only a locally protected input source, for example `humbleblood auth login < /path/to/protected-cookie-file`. Never put the cookie in arguments, shell history, environment variables, config, a URL, or a chat message.
- `humbleblood auth update` requires an existing file credential, then validates and atomically replaces it. Invalid or oversized input is rejected before replacement. The previous file is preserved for failures before rename. If directory sync reports an I/O failure after rename, the command returns an error even though the new entry may already be visible. Check status before retrying in that case.
- `humbleblood auth logout` removes the local file and is idempotent. Local deletion is not guaranteed forensic erasure and does not revoke a provider-side session.
- `humbleblood auth test` currently exits with a policy-blocked result. The central live gate rejects it before credential-store access unless live access, separate owner authorization, and provider access verification are all present. It makes no provider request.
Login reports that a syntactically valid credential was stored, not that it is authenticated. The parser accepts one `ory_session_*` name/value pair, rejects control characters and multiple lines, and enforces the 4096-byte bound. No browser credential extraction is performed.

## Session-only and keyring behavior

`storage = "session"` does not persist a credential. `auth status` reports `present: false`; offline `auth login` and `auth update` do not pretend to store a session. Future gated operations may request a transient credential for that process only.

With `storage = "keyring"`, auth operations fail with a backend-unavailable diagnostic and explain how to opt into file storage. The host's keyring is not inspected or used. No keyring integration is claimed.

## Lifecycle and limitations

Session cookies expire and may be invalidated by the provider. Rotate them with `auth update` after local renewal. `auth logout` only deletes the local copy. Humbleblood does not automatically delete a credential after a transient network failure.

Blood's `std.crypto` is unaudited and pre-alpha. The current credential-store path does not use it. Memory clearing is best effort; the process, operating system, filesystem, swap, and backups can retain data beyond application-level zeroization.

The loopback-only network-namespace gate (`scripts/netns-test.sh`) skips the credential file-ownership tests (tagged `userns`) because a root-mapped user namespace cannot represent real-root ownership of path components such as `/` and `/home`. Those tests make no network calls and run in the standard suite.
This implementation is scoped to Linux x86_64 on NixOS WSL2 and Blood 0.0.28. Live access remains disabled and unauthorized. See `docs/security.md` for the overall security posture.
