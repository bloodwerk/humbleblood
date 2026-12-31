# Milestone evidence and acceptance reconciliation

This document audits the implementation brief's section 12 (testing strategy), section 13
(CI and packaging), and section 14 (milestones and acceptance gates) against recorded
evidence. Check IDs refer to taskledger-managed command records.

## Targets

| Target | Status |
| --- | --- |
| Linux x86_64 (NixOS WSL2) | Tested. All evidence in this document was produced here |
| Windows x64 | **Waived for the MVP** by owner decision. Not tested, not claimed |
| Linux ARM64, macOS, Android/Termux | Out of scope. Probe attempts failed and are recorded in `docs/feasibility.md` |

Compiler: Blood 0.0.28 (pinned; release checksum verified in `docs/reference.md`).
Commands used: `blood check`, `blood lint` (0 findings required), `blood test
--all-reaching`, `blood build --release`, `bash scripts/netns-test.sh`,
`bash scripts/package.sh`, `bash scripts/smoke.sh`.

## Section 12 acceptance matrix

All test evidence is synthetic. The loopback HTTP fixture is a test-only Python
dependency (`transport_tests.blood`), bound to `127.0.0.1` on an ephemeral port, with
no real account data. The full suite runs inside a network namespace with loopback only
(`scripts/netns-test.sh`), so unexpected network use fails the build.

| Area | Required cases | Coverage | Status |
| --- | --- | --- | --- |
| Parser | escaped strings, split chunks, malformed frames, missing fields, duplicates, unknown types, depth/size bounds | `protocol_tests.blood`: split chunks and escaped Unicode, chunk types and escaped payloads, absent RSC vs malformed chunk vs unsupported shapes, missing fields/unsafe hrefs/conflicting duplicates, HTML and depth bounds, unknown entitlement/platform/file types ignored, invalid checksums and unsafe file keys rejected | Covered |
| Auth | valid fixture, expired session, login redirect, challenge, no secret in logs/argv | `session_tests.blood` (valid cookie, bounded input, control/multiline rejection); `transport_tests.blood` (login redirect classification, argv carries policy only, session travels via stdin config, body/headers never echo the secret); `discovery_tests.blood` (logged-out marker terminal raw and escaped, 401/403 denial terminal before any download) | Covered except live challenge/bot-check shapes; the policy treats them as terminal 403 and the stop behavior is tested |
| Signing | valid mapping, ambiguous action, stale action, missing file, expiry, unapproved CDN, no cookie forwarding | `signing_tests.blood` (exact nested mapping, duplicate-id tolerance, ambiguous action ids, denial/conflict/wrong-shape/bad-expiry replies, missing file and ambiguous file selection, request shape, cache expiry and clearing); `discovery_tests.blood` (stale action rediscovered once with asserted new id, second stale reply stops, unapproved CDN fails closed before download, signing POST carries session while CDN GET does not) | Covered |
| HTTP | timeout, 429 Retry-After, 5xx, 401/403 stop, redirect validation, TLS failure, cancellation | `transport_tests.blood` (slow loopback server timeout classified `TransportError.Timeout` and never an empty success, status classes for 401/403/429/5xx, numeric `Retry-After` parsing, login redirect validation, fake-time pacing); `probes/probes_tests.blood` (child abort/cancellation reaping); `transfer_tests.blood` (cancelled response preserves a validator-backed partial) | Covered except TLS failure: the host policy forbids local TLS endpoints, so no offline fixture exists; a TLS failure maps to the same fail-closed curl-error path as other transport failures and needs live evidence |
| Resume | correct 206, wrong range, 200 fallback, 416, changed validator, truncated segment | `transfer_tests.blood`: validated prefix resume over 206, wrong-range and changed-validator rejection, full 200 fallback after validator change, 416 completion of a full partial, prefix-hash reconciliation that truncates uncheckpointed bytes and discards tampered or short partials | Covered |
| Integrity | hex/base64 MD5, invalid hash, wrong size, wrong checksum, no publisher hash, local tampering | `probes/probes_tests.blood` (MD5 vector, base64 canonical padding); `protocol_tests.blood` (hex/base64 MD5 normalization, invalid checksums refused); `transfer_tests.blood` (publisher MD5 and format gates, wrong size and wrong checksum quarantined, publisher verification recorded); `planner_tests.blood` (no publisher hash plans `VerifyLocal`, corrupt records plan review); `archive_ops_tests.blood` (local tampering detected without replacing the baseline) | Covered |
| Archive | collision, traversal, symlink, Windows reserved names, Unicode, duplicate content, changed version | `archive_state_tests.blood` (reserved names and traversal refused in naming, symlink and case-insensitive collision refusal, length-prefixed Unicode identifiers, journal/migration round trips); `archive_ops_tests.blood` (same-named distinct content stays separate, idempotent import); schema migrations v1 through v5 | Covered |
| State | partial scan, disappearance guard, lock contention, interrupted commit, migration, disk full | `discovery_tests.blood` (incomplete scan never marks unavailable, whole-purchase and mass-removal guards); `archive_state_tests.blood` (lock contention via `try_lock_path`, interrupted commit journal recovery, atomic abort); migrations v1-v5; `transfer_tests.blood` (simulated disk exhaustion preserves the validated prefix) | Covered |
| CLI | help, JSON schema, exit codes, dry-run no network, offline commands no network | `main_tests.blood` (typed argument parsing, path precedence, config parsing, init safety); `archive_ops_tests.blood` (JSON round trip, portable CSV); `scripts/smoke.sh` (help exits 0, invalid input exits 2, live-disabled backup exits 4, offline commands run compiler-free); netns gate proves dry-run and offline commands make no network calls | Covered; exit codes 1/3/5/6/130 mappings are documented and exercised at library level, with 3 (authentication required) reachable only after the live gate opens |
| Security | CRLF injection, curl config injection, URL scheme/host rejection, secret redaction, no credentials in exports | `transport_tests.blood` (header CRLF injection and curl-config injection refused, scheme/host/userinfo/fragment policy, argv and body redaction assertions); `session_tests.blood` (cookie value validation); `archive_ops_tests.blood` (exports contain no absolute paths); signing selection never falls back to another URL | Covered |

Additional section 12 requirements: synthetic EPUB/PDF/ZIP fixtures (all suites),
injected fake clock for rate-limit behavior (`transport_tests.blood`), deterministic
planning (`planner_tests.blood` double-run equality), parser robustness, schema
migration, naming, integrity and recovery (rows above), and a large synthetic file
probe measuring bounded memory for 64 MiB SHA-256 and MD5 hashing
(`probes/probes_tests.blood`, `docs/feasibility.md`). CI fails on test failures, missing
license/notice files, or any external network use by tests
(`.github/workflows/ci.yml`, `scripts/netns-test.sh`).

Latest full evidence: `check-0339` (check + lint 0 findings + 66/66 tests under the
loopback-only namespace), `check-0340` (repackage + compiler-free smoke with exit-code
assertions). Area evidence: `check-0235` (protocol), `check-0267` (transport/session),
`check-0305` (transfer), `check-0321` (signing/discovery), `check-0334` (reproducible
archive), `check-0335` (pinned CI inspection).

## Section 13 CI and packaging

- CI runs only Linux x86_64 on `ubuntu-24.04` with SHA-pinned actions
  (`actions/checkout` v7.0.1, `actions/upload-artifact` v7.0.2) and least-privilege
  `contents: read`. The Windows job is waived with the MVP deviation and is not tested.
- The Blood toolchain is checksum-pinned (0.0.28, `6722f48e...`) and verified at install.
- Release artifacts are `humbleblood-<version>-<os>-<arch>.tar.gz` with executable,
  README, LICENSE, THIRD_PARTY_NOTICES, docs, and SHA256SUMS (payload and archive).
- `scripts/package.sh` produced a bit-for-bit reproducible archive across two builds
  (`check-0334`); binary reproducibility is not otherwise claimed.
- Clean-host smoke runs the packaged binary with only `curl` and `md5sum` on PATH
  (`check-0333`, `check-0340`).
- Minimum curl version: only curl 8.23.0 was exercised (`docs/transport.md`). The
  features used are long-standing, but no lower bound is verified and none is claimed.
- Version source: the version constant in `main.blood` matches the package script and
  docs (single source per release task; Git-tag derivation is not supported by the
  pinned tooling and is documented as such).

## Section 14 milestones

| Milestone | Status | Evidence |
| --- | --- | --- |
| M0 feasibility | Done on Linux x86_64; Windows half waived | `probes/`, `docs/reference.md`, `docs/feasibility.md`; failed ARM64/Windows attempts recorded as blockers |
| M1 offline core | Done on Linux x86_64; Windows half waived | Full suite `check-0339`, CLI smoke `check-0340` |
| M2 protocol parser | Done | `protocol_tests.blood`, `docs/protocol.md`; no live traffic, netns-enforced |
| M3 transport and download engine | Done | `transport_tests.blood` loopback integration, `transfer_tests.blood` resume/integrity/crash, injection and policy tests |
| M4 mocked live adapter | Done at mock level | `discovery_tests.blood`, `signing_tests.blood`, `docs/discovery.md`; no live smoke performed because authorization is absent |
| M5 packaging | Done on Linux x86_64; Windows smoke waived | `check-0332` to `check-0335`, `check-0340`, docs |
| M6 optional (Termux, SQLite, Calibre, terminal UI) | Not started | Required to stay closed until MVP acceptance |

Offline MVP definition of done: initialize, import, verify, list, and export work on
Linux x86_64 (Windows waived); dry-run is deterministic; no secret leakage demonstrated
by the transport, session, and export tests; live access is disabled by default and
`backup` exits 4 without `--dry-run`; tests and documentation complete. **Satisfied on
the tested target.**

## Acceptance criteria

| Criterion | Status |
| --- | --- |
| ac-0001 | Satisfied on Linux x86_64 (native probes: CLI/types/errors, Unicode JSON, base64, atomic replacement and permissions, bounded 64 MiB SHA-256, MD5, timing, subprocesses, cancellation, loopback curl with secrets via stdin). Windows waived (recorded deviation) |
| ac-0002 | Satisfied on Linux x86_64 (offline CLI lifecycle, deterministic plans, safe paths, recoverable state, sanitized exports, netns-enforced no network). Windows waived (recorded deviation) |
| ac-0003 | Satisfied (synthetic fixtures reproduce the pinned-source behavior; malformed and ambiguous data rejected within documented bounds) |
| ac-0004 | Satisfied (loopback transport policy, secret isolation, validated resume, integrity quarantine, crash recovery, verified books never overwritten) |
| ac-0005 | Satisfied (mocked scan, exact signing, download, and repeat skip pass; live access disabled by default; denial terminal) |
| ac-0006 | Satisfied on Linux x86_64 (pinned CI, archive contents, checksums, notices, documented usage, compiler-free smoke). Windows waived (recorded deviation) |
| ac-0007 | **Waived by owner decision; deferred** (blocked on authorization, see below) |

## Full downloader authorization gate (ac-0007)

**Status: blocked. Live validation is not claimed.**

Owner decision (recorded in the task ledger, 2026-12-30): the full downloader live
validation is deferred and the task is accepted for the offline MVP scope. The
criterion ac-0007 is waived for this task and carried forward as follow-up work behind
the same authorization gate.

The full downloader requires, per the brief and ac-0007: separately approved and
provider-authorized live evidence for one legitimate asset downloaded and verified, a
repeat run that skips it, and an interruption that resumes safely, with access denial
stopping the run.

Present state:

- No owner authorization for a live smoke test has been recorded, and no provider
  authorization exists. **No Humble host was contacted at any point in this project.**
- All discovery, signing, and download behavior is proven against mocks and loopback
  only (`docs/discovery.md`, `docs/transfer.md`).
- The transport host policy has no live Humble or CDN hosts configured; live use fails
  closed at the policy and the `network.live_enabled` gate.

To unblock, all of the following are required: explicit recorded owner approval;
provider authorization for live testing; an updated transport policy naming the exact
hosts; the three live evidence cases above plus a denial-stop observation; and a
separate validation pass. Until then this criterion remains blocked and the MVP is
complete only for the offline scope.

## Known gaps

1. TLS failure classification has no offline fixture (the policy forbids loopback
   HTTPS); it shares the fail-closed curl-error path and needs live evidence.
2. Live challenge/bot-check page shapes are not fixture-tested; the terminal-403 policy
   behavior is.
3. Windows x64 is untested under the recorded waiver.
4. CLI exit codes 1/3/5/6/130 are documented but not asserted end to end; 3 requires
   the live gate.
5. Minimum curl version below 8.23.0 is not verified and not claimed.
