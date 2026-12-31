# Security posture

## Threat model

The operator runs humbleblood on their own machine with their own Humble session.
Goals: keep the session cookie and signed URLs out of durable state and process
surfaces; never write unverified content to the archive; never contact hosts outside
the configured policy; never execute downloaded content. Non-goals: protecting against
a compromised host or kernel, hiding the archive's existence, or hardening Humble's
own service.

## Credentials and ephemeral secrets

- Session cookies are accepted only through protected input (hidden TTY prompt or a
  bounded stdin read), validated by name and value, and held in a zeroized buffer.
  They are not accepted via argv or environment variables. When the user explicitly
  selects the file backend, the cookie is persisted as plaintext in a protected file,
  never in config, inventory, journal, sidecars, logs, or exports.
- curl receives URL, headers, and cookie through its stdin configuration, never argv,
  so the cookie cannot appear in process listings or shell history. Curl stderr and raw
  headers stay in process memory and are never echoed.
- Signed URLs and their expiry are ephemeral: resolved just in time, cached in memory
  only until expiry, discarded after the run, and never persisted or logged.
- Exports and error output are sanitized; absolute user paths, cookies, signed URLs,
  and raw authenticated pages are excluded.

## Network policy

HTTPS is allowed only for explicitly configured hosts. The generic production policy has no allowed hosts. The gated session-status client is pinned to the reviewed Humble origin and path. Userinfo, fragments, and non-default ports are rejected. Plain HTTP is accepted only for `127.0.0.1` under a test-only policy that cannot be selected through CLI or config. A session cookie requires an exact matching session host and is never sent to a different CDN host. Denials (401, 403, login redirects, logged-out markers) are terminal. The broad provider gate remains closed because provider access verification is absent. A separate session-status gate permits only the fixed auth check when live access is enabled and the recorded bounded owner authorization applies. That authorization is documented in `docs/humbleblood-v0.2.0-decisions.md`. CI runs tests inside a loopback-only network namespace (`scripts/netns-test.sh`).

## Integrity

Downloads are committed only after size, format-signature, and available publisher
hash checks (publisher MD5 via the external `md5sum` tool). SHA-256 of every local
artifact is recorded and re-checkable with `humbleblood verify`. Failures are
quarantined in a private directory and marked; they are never published at the
destination path. Path handling rejects traversal, symlinks, reserved device names,
and case-insensitive collisions.

## Cryptographic caveat

SHA-256 and MD5 hashing use Blood `std.crypto`, which is unaudited and pre-alpha. It
is approved for this experimental MVP but is **not production-safe**. Publisher MD5
verification additionally depends on the system `md5sum` binary. Do not treat these
checks as a substitute for a vetted cryptographic library in a production setting.

## Residual risks

- The pre-alpha Blood runtime itself is unaudited.
- Integrity metadata comes from the provider; a compromised provider can serve
  consistently wrong hashes. Where no publisher hash exists, artifacts are recorded as
  `LocalOnly` and require local verification.
- Retry and pacing policy is conservative (manual reruns); there is no automatic
  recovery daemon.
