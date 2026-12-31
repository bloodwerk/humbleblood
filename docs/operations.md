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
humbleblood status                       # scan state, artifact counts
humbleblood export --format csv          # portable sanitized inventory
humbleblood backup --dry-run             # deterministic plan from cached metadata
```

All commands are offline. `backup` without `--dry-run` fails closed with exit code 4
because live access is disabled (`network.live_enabled = false`).

## Live-access gate

Live discovery, signing, and download require all of the following before they may be
enabled in code or configuration:

1. Explicit owner authorization recorded in the task ledger.
2. Provider-authorized live evidence for one verified asset, a repeat-skip run, and an
   interruption-recovery run.
3. An updated transport host policy naming the exact Humble and CDN hosts.

Until then, live use is unauthorized. Session cookies must never be supplied to any
unauthorized run. See [security.md](security.md).

## Maintenance

### State and migrations
The inventory is schema-versioned (currently schema 5). Older archives migrate
automatically on first load and are preserved by the journal. Never hand-edit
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
