# humbleblood

Local-first archive for purchased DRM-free ebooks (EPUB, PDF, CBZ), implemented in
Blood. It downloads through shell-free curl with protected session input, verifies
every file before commit, keeps a schema-versioned inventory with a recovery journal,
and exports sanitized portable metadata.

## Status and scope

- MVP target: **Linux x86_64 on NixOS WSL2**. No other platform or distribution is
  claimed or tested.
- **Live Humble access is disabled by default.** Only the gated fixed-origin session-status
  check is authorized. Broader provider operations remain blocked until separate recorded
  authorization and provider format evidence exist; `backup` runs in `--dry-run` planning
  mode only.
- Built with the pre-alpha Blood toolchain; `std.crypto` is unaudited and not
  production-safe. See [docs/security.md](docs/security.md).

## Build

Requires Blood 0.0.30 plus `curl` and `md5sum` at runtime.

```
blood test --all-reaching
blood build --release -o humbleblood
```

Or install a packaged release archive (binary needs only `curl` and `md5sum`):

```
tar -xzf humbleblood-0.1.0-linux-x86_64.tar.gz
cd humbleblood-0.1.0-linux-x86_64
./humbleblood --config ./config.toml --archive ~/Books/HumbleBundle init
```

## Usage

```
humbleblood init                          # create config and archive
humbleblood auth login                    # stores a locally entered raw value or Ory cookie pair
humbleblood auth login --input-format raw # raw value containing equals signs
humbleblood auth login --verify            # gated session check before credential storage
humbleblood auth test                      # fixed-origin session check only
humbleblood import PATH                   # copy an existing ebook in
humbleblood verify                        # recheck local artifacts
humbleblood library list                  # list the offline library
humbleblood library show ID               # inspect one cached asset
humbleblood library status                 # cached scan and artifact state
humbleblood library search QUERY           # search cached metadata
humbleblood library sync [--dry-run]        # normal sync gated; dry-run is local-only
humbleblood status                        # offline scan and artifact state
humbleblood export --format json|csv      # portable sanitized inventory
humbleblood backup --dry-run [--format]   # deterministic offline plan
humbleblood download plan ID             # offline selected-download plan
humbleblood download run ID              # selected execution; live provider gate remains closed
humbleblood download status              # committed artifact verification summary
```

Configuration precedence is `--config`, `HUMBLEBLOOD_CONFIG`, then `${XDG_CONFIG_HOME:-$HOME/.config}/humbleblood/config.toml`. Archive precedence is `--archive`, `HUMBLEBLOOD_ARCHIVE`, then `archive.path`. See [config.example.toml](config.example.toml) for supported settings. `init` never overwrites an existing config. `network.live_enabled` is not owner authorization.


Session verification requires `network.live_enabled = true` and the separately recorded owner authorization. It is limited to the fixed session-status endpoint; broader provider actions remain blocked while access is unverified. The owner reported successful verified login and auth-test session checks on 2027-01-01. No library, discovery, signing, or download request has been made.
Exit codes: 0 success, 1 operational failure, 2 invalid input, 3 authentication
required, 4 access denied or policy blocked, 5 partial completion, 6 integrity
failure, 130 interrupted.

## Session setup and limits

Persistent credentials require explicit selection of the file backend in `config.toml`.
The keyring backend fails closed and never falls back. Supply the cookie only through the
hidden prompt or protected stdin, for example:

```
humbleblood auth login < /path/to/protected-cookie-file
humbleblood auth login --input-format raw < /path/to/protected-cookie-file
humbleblood auth login --verify
humbleblood auth test
```

Never place the cookie in argv, environment variables, config, shell history, URLs, or
chat messages. `auth login` and `auth update` are offline unless `--verify` is given.
`auth update` atomically replaces the stored file only after validation and, with
`--verify`, authenticated session status. `auth logout` removes the local copy only. See
[docs/authentication.md](docs/authentication.md) for input formats, storage caveats, and
troubleshooting.

Provider-facing session checks require `network.live_enabled = true` and the separately
recorded owner authorization. Session-status success does not establish library,
purchase, signing, or download compatibility. Stop on protocol mismatch, denial,
redirect, rate limit, unexpected host, or TLS failure; never retry a denial or work
around a changed wire format.

## Documentation

| Document | Contents |
| --- | --- |
| [docs/operations.md](docs/operations.md) | Installation, daily operation, live-access gate, maintenance and recovery |
| [docs/architecture.md](docs/architecture.md) | Module map, data flow, state model |
| [docs/security.md](docs/security.md) | Threat model, secret handling, integrity posture |
| [docs/protocol.md](docs/protocol.md) | Observed RSC protocol shapes and parser bounds |
| [docs/transport.md](docs/transport.md) | Session input and HTTP transport policy |
| [docs/transfer.md](docs/transfer.md) | Verified resumable transfers and crash recovery |
| [docs/discovery.md](docs/discovery.md) | Mocked discovery, just-in-time signing, scan safeguards |
| [docs/reference.md](docs/reference.md) | Pinned upstream and toolchain references |
| [docs/feasibility.md](docs/feasibility.md) | Probed Blood capabilities |
| [docs/evidence.md](docs/evidence.md) | Milestone and acceptance-criteria evidence audit |

## License

MIT, see [LICENSE](LICENSE). Third-party notices: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
