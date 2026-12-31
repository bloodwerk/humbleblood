# Architecture

Humbleblood is one Blood package (`humbleblood`) with a strict separation between pure
decisions and effects. Live network access is centralized behind one transport policy;
no other module may open sockets or spawn network processes.

## Module map

| Module | Role |
| --- | --- |
| `main.blood` | CLI parsing, configuration resolution, command dispatch, exit-code mapping |
| `archive_state.blood` | Schema-versioned inventory, safe naming, revisions, recovery journal, locking, migrations |
| `archive_ops.blood` | Offline import, hashing, verification, status, list, JSON/CSV export |
| `planner.blood` | Pure backup planning (filters, skips, resumes, review, dedup) plus state-backed dry-run input builders |
| `protocol.blood` | Bounded synthetic RSC parsing into typed purchases and ebook assets |
| `session.blood` | Protected session-cookie input, validation, zeroization |
| `transport.blood` | Host-pinned curl and fake transports, status classification, pacing, bounded responses |
| `transfer.blood` | Resumable verified file transfer, checkpoints, quarantine, crash reconciliation |
| `signing.blood` | Bounded action discovery, exact signed-URL mapping, ephemeral signing cache |
| `discovery.blood` | Mock provider, gated library scan, disappearance guard, mocked backup flow |

Tests mirror the modules (`*_tests.blood`). `probes/` holds capability probes used for
the feasibility gate and is not part of the application.

## Data flow

```
library/purchase pages (synthetic RSC)
    -> protocol.blood        typed Purchase / EbookAsset
    -> discovery.blood       ScanReport -> apply_scan -> inventory (schema 5)
    -> planner.blood         PlanAction[] (pure)
    -> signing.blood         just-in-time signed URL (ephemeral)
    -> transfer.blood        verified commit -> LocalArtifact record
    -> archive_ops.blood     verify / status / export
```

The transport is the only network boundary: `curl` is spawned directly with an argv
array, and every request passes the host policy (`transport.blood`). Mock tests replace
the transport with an in-memory provider that enforces the same policy.

## State model

The archive holds one JSON inventory (`.humbleblood/inventory.json`) plus an
append-only journal of generation snapshots. Every persisted save bumps the generation
by exactly one and writes the snapshot before replacing the inventory, so a crash at
any point recovers to the newest complete generation. Assets keep old `~rN` revisions;
local artifacts record size, SHA-256, optional publisher MD5, verification status, and
integrity status. Transfers use private partial files and durable checkpoints; see
[transfer.md](transfer.md).

## Cross-cutting rules

- Fail closed on ambiguity, incompatible shapes, unsafe paths, and restrictions.
- Credentials are session-only by default and never reach persistent state.
- Determinism: plans are stable-ordered and dry-run has no network effect.
- Every behavior change updates the matching document in `docs/`.
