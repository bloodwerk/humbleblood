# Milestone evidence and acceptance reconciliation

This document reconciles the implementation brief's testing and delivery gates with
recorded evidence for task-0004. Check IDs refer to taskledger-managed command records.

## Targets and toolchain

| Target | Status |
| --- | --- |
| Linux x86_64 (NixOS WSL2) | Tested. All evidence in this document was produced here |
| Windows x64 | **Waived for the MVP** by owner decision. Not tested, not claimed |
| Linux ARM64, macOS, Android/Termux | Out of scope. Probe attempts failed and are recorded in `docs/feasibility.md` |

Compiler: Blood 0.0.28 (pinned). All tests use synthetic inputs, fake credentials, and
mock or loopback transports. The loopback fixture is bound to `127.0.0.1`; the netns
suite runs with only loopback available. CI remains offline with respect to Humble.

## Live-validation status

Recorded owner authorization permits bounded validation, but only the fixed-origin
session-status check has live evidence:

- On 2027-01-01 the owner reported that `./humbleblood auth login --verify` returned
  authenticated and stored the credential, and that `./humbleblood auth test` returned
  authenticated. Only these safe statuses were recorded.
- No live library, purchase-detail, discovery, signing, or download request has been
  made. No raw authenticated page, cookie, signed URL, or account metadata is recorded.
- Session-status success does not establish library, purchase, signing, or download
  compatibility. The signing request shape also remains unresolved between the observed
  purchase-page route and the brief's content-route description.
- The broader provider gate remains closed. `library sync` without `--dry-run` and
  `download run` stop at the gate before any network request.

## Supported commands

Offline commands read or update local state only: `init`, `import`, `verify`, `status`,
`library list`, `library show`, `library status`, `library search`,
`library sync --dry-run`, `download plan`, `download status`, `backup --dry-run`,
`export`, `doctor`, and `auth login`, `auth update`, `auth status`, `auth logout`
without `--verify`.

Provider-facing checks require `network.live_enabled = true` and the recorded owner
authorization: `auth login --verify` and `auth test` contact only the fixed-origin
session-status endpoint. Normal `library sync`, `backup` without `--dry-run`,
`download run`, and all live discovery, signing, or transfer paths remain fail-closed.

## Section 10 gate matrix

| Gate | Required evidence | Coverage | Status |
| --- | --- | --- | --- |
| P0 parser | Raw and pair input normalization, boundaries, redaction | `session_tests.blood` (bounded raw/pair input, terminal newline handling, control/multiline rejection, alternate cookie names); `auth/lifecycle_tests.blood` (failed verification preserves old credential, authenticated verification replaces it); `scripts/auth-lifecycle-test.sh` (hidden PTY, stdin, invalid input preservation, keyring refusal, blocked `auth test`, no canary leakage) | Covered offline |
| P0 storage | Existing lifecycle tests pass; failed update preserves old bytes | `auth/credential_store_tests.blood` (private directory/file modes, symlink and hard-link refusal, atomic replacement, rotation); `auth/lifecycle_tests.blood`; `scripts/auth-lifecycle-test.sh` | Covered on Linux x86_64 |
| P0 network | Response classification, TLS/redirect policy, gate denial | `transport_tests.blood` (status classes, redirect validation, timeout, pacing, stdin config, CRLF refusal, argv/session redaction); `session_client_tests.blood` (fixed-origin route, response classes); `provider_gate_tests.blood` (gate denial before secret or network); `auth/lifecycle_tests.blood` | Covered except live TLS failure and live challenge shapes; policy fails closed |
| P1 protocol | Synthetic action discovery, RSC, pagination, purchases, signing | `protocol_tests.blood` (bounded RSC parsing, reference checks, UTF-8 lengths, duplicate/missing rows, cycle rejection); `signing_tests.blood` (unique action resolution, selection, expiry, denials); `discovery_tests.blood` (multipart request shape, serial pagination, duplicate reread, stale-action limit, external-script rejection, script byte budget, selected signing/commit) | Covered with synthetic fixtures only |
| P2 catalog | Atomic writes, migration, partial sync retention, offline list | `archive_state_tests.blood` (journal recovery, lock contention, migrations through schema 6); `discovery_tests.blood` (schema-6 metadata, timestamps/provenance, partial-retention and disappearance guards); `archive_ops_tests.blood` (offline search/show/status, sync dry-run, CSV/JSON); `planner_tests.blood` (deterministic ordering) | Covered offline; no live catalog sync performed |
| P3 transfer | Range, checksum, traversal, disk failure, restart | `transfer_tests.blood` (prefix reconciliation, truncation, 206/wrong range, 200 fallback, 416, cancellation, disk exhaustion, checksum/format quarantine, crash reconciliation, unsafe destination, checkpoint identity); `planner_tests.blood` (traversal and collision refusal); `discovery_tests.blood` (selected signing/commit, verified skip, checksum quarantine) | Covered with synthetic fixtures only |
| Live smoke | Explicit approval, local owner credential, redacted result | Owner-reported `auth login --verify` and `auth test` session-status results on 2027-01-01. No broader library or download smoke was performed | **Partial, owner waived**: session status only; live catalog and download smoke were not performed and remain unverified |

## Validation evidence

Final validation commands were run through taskledger:

- `check-0187`: `blood check` passed.
- `check-0188`: `blood lint` passed with 0 findings.
- `check-0189`: `blood test --all-reaching` passed 127 tests, 0 failed, including the
  separate `userns`-tagged ownership tests skipped by the netns gate.
- `check-0190`: `blood build --release -o /tmp/humbleblood-task4` passed.
- `check-0191`: `bash scripts/auth-lifecycle-test.sh /tmp/humbleblood-task4` passed.
- `check-0192`: `bash scripts/netns-test.sh` passed (120 tests, loopback-only gate).
- `check-0193`: compiler-free packaged-binary smoke passed, including offline library
  commands, sync dry-run safety flags, exit-code checks, and auth lifecycle.
- `check-0194`: `git diff --check` passed.

No offline test fails in the recorded final suite. Live provider compatibility is not
claimed.

## Task acceptance criteria

| Criterion | Status |
| --- | --- |
| ac-0001 | Covered offline: raw and pair input normalize through hidden TTY and stdin within bounds; malformed or oversized input leaks nothing and preserves prior credentials (`session_tests`, `auth/lifecycle_tests`, auth lifecycle script) |
| ac-0002 | Covered offline: gate denial precedes secret access and network; session response classes are tested; credentials stay origin-bound; failed verification never replaces storage (`provider_gate_tests`, `session_client_tests`, `auth/lifecycle_tests`). Live session status was reported by the owner; live TLS/challenge shapes are not fixture-tested |
| ac-0003 | Covered synthetically: bounded action discovery, RSC, pagination, purchase, signing, and selected download tests demonstrate success and explicit drift failures; signed data and cookies are not persisted (`protocol_tests`, `signing_tests`, `discovery_tests`) |
| ac-0004 | Covered offline: deterministic catalog queries, migrations through schema 6, locking, interrupted publication, dry runs, and partial/empty scan safeguards preserve existing archives (`archive_state_tests`, `archive_ops_tests`, `discovery_tests`, `planner_tests`) |
| ac-0005 | Covered synthetically: selected transfers use planner decisions and transfer checks for traversal/collision, validated ranges and identity, quarantine, safe publication, and verification counts (`transfer_tests`, `planner_tests`, `discovery_tests`, `archive_ops_tests`). Live transfer is gated |
| ac-0006 | **Waived by owner**: separately authorized session-status smoke results are recorded as redacted owner-reported evidence. The bounded live library smoke was not performed because broader provider formats remain unverified and the gate stays closed. The owner explicitly waived this criterion in the harness to complete the task without live smoke |
| ac-0007 | Met by this document and the operator docs: supported commands, limitations, schema and security decisions, actual validation evidence, and remaining blockers are documented |

## Schema and security decisions

- Inventory schema is version 6. Migrations through version 5 preserve existing archives
  and are journaled. Schema 6 adds content and product-entitlement identifiers,
  first/last-seen timestamps, metadata provenance, and explicit scan completeness.
- Partial scans retain unseen prior rows, mark the scan incomplete, and never
  automatically delete absent items. Complete empty results require conservative
  handling.
- Metadata provenance distinguishes source-reviewed synthetic metadata from
  owner-verified evidence and unknown local state. Local imports remain unknown for
  provider provenance.
- Session cookies never enter config, argv, environment, inventory, journals, logs,
  exports, or sidecars. The explicitly selected file backend stores the cookie as
  protected plaintext outside the archive; keyring is unavailable and never falls back.
- Signed URLs and expiry stay in memory only. CDN requests never carry the session
  cookie. Raw authenticated pages and responses are not persisted.
- Transfers publish only verified bytes and quarantine size, format, or publisher
  checksum failures. Blood `std.crypto` remains unaudited and pre-alpha.

## Known gaps and blockers

1. Live library, purchase, signing, and download wire formats are unverified. The signing
   request remains gated and its path/router-state shape must be resolved from
   separately authorized, redacted read-only evidence or an authoritative contract.
2. The broader provider gate is closed: no live library sync, catalog smoke, or
   selected download run has been performed. Normal `library sync` and `download run`
   stop at the gate.
3. TLS failure classification and live challenge/bot-check shapes have no live fixture;
   they share terminal fail-closed policy paths.
4. Windows x64 is untested under the recorded waiver. Linux ARM64, macOS, and Termux
   remain out of scope.
5. CLI exit codes 1, 3, 5, 6, and 130 are documented, with library-level coverage; exit
   code 3 requires the live gate to be exercised end to end.
6. Minimum curl version below 8.23.0 is not verified and not claimed.

## Completion report for task-0004

Implemented session input normalization, fixed-origin session-status verification,
transactional verified login/update, bounded RSC and action discovery, synthetic
signing and library enumeration, schema-6 durable catalog metadata and migration,
offline library commands with local-only sync dry-run, selected download plan/status and
synthetic selected execution, fail-closed gates for all broader provider actions, and
updated operator and evidence documentation.

Changed tracked files:

- `README.md`
- `docs/architecture.md`
- `docs/authentication.md`
- `docs/discovery.md`
- `docs/evidence.md`
- `docs/humbleblood-v0.2.0-decisions.md`
- `docs/operations.md`
- `docs/protocol.md`
- `docs/transfer.md`
- `docs/transport.md`
- `scripts/smoke.sh`
- `src/humbleblood/archive_ops.blood`
- `src/humbleblood/archive_ops_tests.blood`
- `src/humbleblood/archive_state.blood`
- `src/humbleblood/archive_state_tests.blood`
- `src/humbleblood/cli/arguments.blood`
- `src/humbleblood/discovery.blood`
- `src/humbleblood/discovery_tests.blood`
- `src/humbleblood/main.blood`
- `src/humbleblood/main_tests.blood`
- `src/humbleblood/planner.blood`
- `src/humbleblood/planner_tests.blood`
- `src/humbleblood/protocol.blood`
- `src/humbleblood/protocol_tests.blood`
- `src/humbleblood/session_client.blood`
- `src/humbleblood/session_client_tests.blood`
- `src/humbleblood/signing.blood`
- `src/humbleblood/transfer_tests.blood`
- `src/humbleblood/transport.blood`
- `src/humbleblood/transport_tests.blood`

`src/humbleblood/session_client.blood` and `session_client_tests.blood` were introduced
earlier in this task and are included in the task change history. Live validation
occurred only for the owner-reported fixed-origin session-status checks on 2027-01-01;
the owner waived ac-0006 in the harness to complete the task without the bounded live
library smoke, and no live library or download validation occurred.
