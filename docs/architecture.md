# Architecture

Humbleblood is one Blood package (`humbleblood`) with a strict separation between pure
decisions and effects. Live network access is centralized behind one transport policy;
no other module may open sockets or spawn network processes.

## Module map

| Module | Role |
| --- | --- |
| `src/humbleblood/main.blood` | Application orchestration and exit-code mapping |
| `src/humbleblood/cli/arguments.blood` | Typed global options and command argument schema |
| `src/humbleblood/config/settings.blood` | TOML defaults, typed settings and conservative validation |
| `src/humbleblood/archive_state.blood` | Schema-versioned inventory, safe naming, revisions, recovery journal, locking, migrations |
| `src/humbleblood/archive_ops.blood` | Offline import, hashing, verification, list/show/search/status, JSON/CSV export |
| `src/humbleblood/planner.blood` | Pure backup and selected-download planning (filters, skips, resumes, review, dedup) |
| `src/humbleblood/protocol.blood` | Bounded synthetic RSC parsing into typed purchases and ebook assets |
| `src/humbleblood/session.blood` | Protected session-cookie input, validation, zeroization |
| `src/humbleblood/transport.blood` | Host-pinned curl and fake transports, status classification, pacing, bounded responses |
| `src/humbleblood/transfer.blood` | Resumable verified file transfer, checkpoints, quarantine, crash reconciliation |
| `src/humbleblood/signing.blood` | Bounded action discovery, exact signed-URL mapping, ephemeral signing cache |
| `src/humbleblood/discovery.blood` | Mock provider, gated library scan, disappearance guard, mocked backup flow |

Tests remain beside modules as `src/humbleblood/*_tests.blood`. `probes/` holds capability probes used for
the feasibility gate and is not part of the application.

## Data flow

```
library/purchase pages (synthetic RSC)
    -> src/humbleblood/protocol.blood        typed Purchase / EbookAsset
    -> src/humbleblood/discovery.blood       ScanReport -> apply_scan -> inventory (schema 6)
    -> src/humbleblood/planner.blood         PlanAction[] (offline)
    -> src/humbleblood/signing.blood         just-in-time signed URL (ephemeral)
    -> src/humbleblood/transfer.blood        verified commit -> LocalArtifact record
    -> src/humbleblood/archive_ops.blood     verify / library list/show/search/status / gated sync / export
```

The transport is the only network boundary: `curl` is spawned directly with an argv
array, and every request passes the host policy (`src/humbleblood/transport.blood`). Mock tests replace
the transport with an in-memory provider that enforces the same policy.

## State model

The archive holds one JSON inventory (`.humbleblood/inventory.json`) plus an
append-only journal of generation snapshots. Every persisted save bumps the generation
by exactly one and writes the snapshot before replacing the inventory, so a crash at
any point recovers to the newest complete generation. Assets keep old `~rN` revisions;
local artifacts record size, SHA-256, optional publisher MD5, verification status, and
integrity status. Transfers use private partial files and durable checkpoints; see
[transfer.md](transfer.md).


Schema 6 also stores optional content and product-entitlement IDs, first/last-seen timestamps, metadata provenance, and global scan completeness. A partial scan updates only seen rows and retains unseen records.
## Cross-cutting rules

- Fail closed on ambiguity, incompatible shapes, unsafe paths, and restrictions.
- Credentials are session-only by default and never reach persistent state.
- Determinism: plans are stable-ordered and dry-run has no network effect.
- Every behavior change updates the matching document in `docs/`.
