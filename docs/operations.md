# Operations and maintenance

## Supported platform

MVP support covers **Linux x86_64 on NixOS WSL2** only. Packaging and smoke procedures
below are validated there. Windows, other Linux distributions, ARM64, and Termux are
out of scope for this release and are not claimed to work.

## Install

Runtime requirements: `curl` and `md5sum` (GNU coreutils). No compiler is needed at
runtime.

```
tar -xzf humbleblood-0.1.0-linux-x86_64.tar.gz
cd humbleblood-0.1.0-linux-x86_64
sha256sum -c SHA256SUMS.txt
```

The archive contains the `humbleblood` binary, `README.md`, `LICENSE`,
`THIRD_PARTY_NOTICES.md`, `docs/`, and `SHA256SUMS.txt` for every payload file. The
checksum of the archive itself is published next to it in `dist/SHA256SUMS.txt`
(release pipeline) or the release notes.

## Daily operation

```
humbleblood init                         # once: config + archive layout
humbleblood import /path/book.epub       # adopt existing files
humbleblood verify                       # recheck local artifacts against SHA-256
humbleblood library list                 # what is in the archive
humbleblood library show ID              # inspect one cached asset
humbleblood library status                # cached scan and artifact state
humbleblood library search QUERY          # search cached metadata
humbleblood library sync [--dry-run]       # normal sync gated; dry-run is local-only
humbleblood status                       # scan state, artifact counts
humbleblood export --format csv          # portable sanitized inventory
humbleblood backup --dry-run             # deterministic plan from cached metadata
humbleblood download plan ID             # offline selected-download plan
humbleblood download run ID              # selected execution; live provider gate remains closed
humbleblood download status              # committed artifact verification summary
```

Offline commands and dry runs do not contact the provider. Only the gated fixed-origin
session checks (`auth login --verify` and `auth test`) may contact the session-status
endpoint when `network.live_enabled = true` and the recorded owner authorization applies.
`backup` without `--dry-run` fails closed with exit code 4.
`library list`, `library show`, `library status`, `library search`, `download plan`, and `download status` read only cached state. `library sync --dry-run` reads that cache, makes no provider request, and makes no catalog changes. Normal `library sync` and `download run` stop at the provider gate before network access; live transfer execution remains unavailable until format evidence is verified.

## Live-access gate

Broad live discovery, signing, and download require all of the following before they may be
enabled in code or configuration:

1. Explicit owner authorization recorded in the task ledger.
2. Provider-authorized live evidence for one verified asset, a repeat-skip run, and an
   interruption-recovery run.
3. An updated transport host policy naming the exact Humble and CDN hosts.

Until then, broader live use is unauthorized and the provider gate remains closed.
The recorded authorization permits only the fixed-origin session-status checks, whose
owner-reported success on 2027-01-01 does not verify library, signing, or download
formats. Session cookies must never be supplied to any unauthorized run. See
[security.md](security.md).

## Maintenance

### State and migrations
The inventory is schema-versioned (currently schema 6) with optional content and
product-entitlement IDs, first/last-seen timestamps, metadata provenance, and explicit
scan completeness. Older archives migrate automatically on first load and are preserved
by the journal. Never hand-edit
`.humbleblood/`; use `verify`, `export`, and the offline commands.

### Crash recovery
Recovery is automatic on the next command: the journal replays the newest complete
generation, interrupted commits are reconciled from partial or destination files, and
uncheckpointed bytes are discarded. Partial downloads resume only when their recorded
prefix hash and validator still match; otherwise they restart safely. Failed integrity
checks leave the offending bytes in `.hb-transfer-*/mismatch` for inspection and never
overwrite a verified book.

### Disk space
Transfers write partials on the same filesystem as the archive. A failed write for lack
of space keeps the last checkpointed prefix intact; free space and rerun. The `mismatch`
quarantine under each transfer directory can be deleted manually once inspected.

### Toolchain updates
The project pins Blood `0.0.28` (`package.blood`, CI). Updating the toolchain is an
explicit task: bump the pin, run the full suite and packaging smoke, and record the
deviation and evidence in the task ledger.

## Packaging and release

```
bash scripts/netns-test.sh   # check, lint, tests with loopback-only network
bash scripts/package.sh      # deterministic archive + checksums + self-check
bash scripts/smoke.sh        # packaged binary with only curl and md5sum on PATH
```

`scripts/package.sh` refuses to package without the pinned toolchain and the required
license/notice files, builds a release binary, stages the archive contents, writes
payload checksums, creates the deterministic tarball (sorted entries, fixed owner and
mtime, `gzip -n`), and verifies its own output. `scripts/smoke.sh` extracts the
archive and runs `init`, `backup --dry-run`, `status`, `import`, `verify`, and `export`
with a PATH that contains only `curl` and `md5sum`, asserting the export contains the
imported book and no absolute paths.

CI (`.github/workflows/ci.yml`) runs the same scripts on `ubuntu-24.04` with pinned
actions and a checksum-pinned Blood toolchain under least-privilege `contents: read`
permissions. Only the Linux x86_64 target is built; the Windows target is waived for
this MVP and is not tested.

## Troubleshooting

| Exit code | Meaning | Action |
| --- | --- | --- |
| 2 | Invalid arguments or config | Fix the command line or `config.toml` |
| 3 | Authentication required | Session expired; rerun the live operation after the gate is open |
| 4 | Access denied / policy blocked / live disabled | Terminal; do not retry. Check the gate and host policy |
| 5 | Partial completion | Rerun; resumable work continues from checkpoints |
| 6 | Integrity failure | Inspect the quarantined bytes; do not delete verified books |
| 130 | Interrupted | Rerun; valid partial state is preserved |
