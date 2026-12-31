# Reference and toolchain review

## Humble downloader reference

Reviewed repository: [federico-moran/humblebundle-downloader](https://github.com/federico-moran/humblebundle-downloader)

Pinned source: `967311932649f06d6bb43e9fcecccd460341580c` (`main`, 2026-12-27, merge commit `Merge pull request #5 from federico-moran/other-platform-and-sha1`). The review checkout was detached at that commit. No source was copied.

Reviewed the complete `README.md`, `docs/design.md`, `src/HumbleLibrary.psm1`, `Get-HumbleLibrary.ps1`, `Update-Calibre.ps1`, all 18 files under `tests/`, and `LICENSE`. The repository is MIT licensed, copyright Federico Moran, 2026. Preserve its license notice if any substantial code or test text is reused. Upstream tests were read but not run here.

### Observed design and behavior

- The current adapter uses `GET /home/library`, purchase pages under `/home/library/<id>`, and a same-origin `Next-Action` POST named `getSignedUrlsForEntitlements`. It reports an RSC payload carried by `self.__next_f.push([1, "..."])`, with `productEntitlementId`, nested `userLibraryItem.entitlements.downloads`, `downloadStruct`, and an `expiresAt`/`signedUrls` response.
- The design reports `cdn.humble.com`, `ory_session_*`, login redirects or `logged_in:false`, newer `other` ebook platform labels, base64 MD5, and bare filenames in `url.web`. It explicitly leaves pagination and session lifetime unresolved. These are pinned-source reports, not a stable API contract, authorization evidence, or permission to send live requests.
- The PowerShell module separates planning and parsing from the main script's HTTP and download loop. Existing behaviors include format/platform filters, content deduplication, updates that preserve old copies, deadline warnings, removal anomaly guards, local MD5/size checks, and optional Calibre EPUB planning.
- The original implementation uses PowerShell web requests, reads and writes JSON/CSV directly, recursively searches RSC JSON, retries broadly, and can renew a session after a login signal. Its paths and behavior are not a security design to port. The new implementation follows the brief's stricter shell-free curl boundary, limits, validation, redaction, no automatic login, and live-access gate instead.
- The tests use made-up page, action, hash, and file data. They cover normal payload extraction and planning, collisions, updates/removals, deadlines, base64 MD5, file-type checks, EPUB ISBNs, and Calibre matching. They do not establish the bounds, hostile-input, secret-isolation, redirect, resume, crash, or provider-authorization guarantees required by this project.
- The source commonly chooses the first matching page/action/reply or flattens signed URL maps by filename. That is insufficient for the brief's uniqueness and exact entitlement/platform/file mapping requirements. Reimplement with bounded parsing and fail-closed ambiguity checks.

### Protocol provenance rule

Treat the fields above as observed only at this commit. `docs/protocol.md` and synthetic fixtures must distinguish those observations from assumptions, must not contain authenticated pages or URLs, and must not invent a CDN allowlist. Do not fall back to the retired `/api/v1/user/order` route. Live access remains disabled unless separately authorized and approved.

## Blood toolchain

The owner selected the already-installed Blood `0.0.28` instead of brief candidate `0.0.26`; this approved deviation is recorded in Taskledger. Pin project work to `0.0.28`.

- Installed executable: `/nix/store/hlzgkqv93xs4s8shyc8riidsz2xifnzz-blood-0.0.28/bin/blood`.
- `blood --version`: `blood 0.0.28 (#de7e0ab5, store vintage #b6a0044a)`.
- SHA-256 of installed executable: `b388c320e2bcb61fa9efd6e1bf86d38168d32baa7729313921160fc2c1800999`.
- Public upstream tag `v0.0.28` resolves to source commit `c3b7430d145ebedb7248e0b92a86780d14c8c211`. Its GitHub release is published and includes Linux x86_64, Linux arm64, macOS arm64, and Windows x86_64 assets plus `SHA256SUMS.txt`.
- Downloaded the Linux x86_64 release archive to a temporary review directory and verified it against the published checksum: `6722f48ec0407017595c0539682077132385607710f1657e3766884a6483365b`. This did not replace the Nix-installed compiler.
- `blood toolchain list` reported no additional toolchains. The host is Linux x86_64 under WSL2, with Clang 21.1.8. Windows PowerShell 5.1 is reachable; this alone is not proof of a Windows Blood compiler or native application test.
- Read the v0.0.28 tag's `docs/guide/{language,packages,effects,bytes,testing}.md`, `std/sys/README.md`, and filesystem/process service definitions, and checked the installed compiler's actual `--help`, `blood guide packages`, and `blood guide effects`. The installed agent Blood skill was also read. The skill file stored in the upstream v0.0.28 tag says its syntax snapshot matches v0.0.27, so use v0.0.28 compiler probes and tagged docs to settle any version-sensitive behavior.
- Blood's package model is one `package.blood`, with `workspace.blood` for multiple packages; it supports native `std.sys.Fs`, `std.sys.Process`, JSON, bytes, test layers, and package-level toolchain pinning. Exact presence in source is not proof that each required behavior is safe or portable. M0 probes must settle argv/stdin separation, streaming, cancellation, private files, hashing, atomic replacement, clocks, TOML/SQLite choice, and native target support before architecture relies on them.

The Blood skill states that `std.crypto` is unaudited and not for production. The user selected it for incremental SHA-256 in this experimental MVP, with GNU `md5sum` invoked directly through Blood only when publisher MD5 verification is needed. The 64 MiB `md5sum` probe passed through `std.sys.Process` on a path with spaces and Unicode. This is not a production safety claim; `md5sum` remains a Linux runtime dependency.

No Blood application code or live Humble request was run during this review.