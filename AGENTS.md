# AGENTS.md

## Project

Humbleblood is a local-first archive for purchased DRM-free ebooks, implemented in
Blood. MVP scope is Linux x86_64 on NixOS WSL2. Live Humble access is disabled and
unauthorized; no code path may contact Humble without a separately recorded owner
authorization.

## Build and test

Toolchain: Blood 0.0.30 (pinned in `package.blood` and `.github/workflows/ci.yml`).

```
blood check                     # type and effect checking
blood lint                      # must report 0 findings
blood test --all-reaching       # full suite
blood build --release -o humbleblood
bash scripts/netns-test.sh      # check+lint+test with loopback-only network
bash scripts/package.sh         # reproducible v0.1.0 archive + checksums
bash scripts/smoke.sh           # compiler-free smoke of the packaged binary
```

## Rules

- Keep live access disabled and fail closed. Denials (401, 403, login redirects,
  explicit logged-out markers) are terminal; never retry around them.
- Secrets stay out of argv, environment variables, logs, exports, journals, and
  sidecars. Session cookies go through protected input and curl stdin config only.
- Signed URLs and expiry are ephemeral: in-memory only, never persisted or logged.
- State changes are schema-versioned with explicit migrations and one journal
  generation per persisted save. Existing archives must keep loading.
- Transfers commit only after size, format-signature, and available publisher hash
  checks; failures go to quarantine, never to the destination path.
- Tests use synthetic fixtures and mock or loopback transports only. No fixture may
  contain captured authenticated content.
- Verify claims against source before documenting them. Record deviations and
  supported-scope limits (Linux x86_64, NixOS WSL2) instead of implying wider support.
- Blood `std.crypto` is unaudited and pre-alpha; keep the caveat in security docs.

## Layout

Module overview lives in `docs/architecture.md`. Behavior details live in
`docs/protocol.md`, `docs/transport.md`, `docs/transfer.md`, and `docs/discovery.md`.
Operation and maintenance live in `docs/operations.md`; security posture in
`docs/security.md`. Keep these documents in sync with code changes.
