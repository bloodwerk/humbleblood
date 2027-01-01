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

The project migrated from Blood `0.0.28` to `0.0.30`; pin project work to `0.0.30`. The original owner-approved `0.0.28` selection instead of brief candidate `0.0.26` is recorded in Taskledger.

- Installed executable: `/nix/store/hl0b3fc12knkypbpvag7ixm0i98kd3qa-blood-0.0.30/bin/blood`.
- `blood --version`: `blood 0.0.30 (#b47e811c, store vintage #0a10e4f8)`.
- SHA-256 of installed executable: `dac8283d98ceaaad1afec050c03a2bcf7944261bfdda198965f829f26b286084`.
- `package.lock` pins `toml` to `refs/tags/v0.0.30` at source commit `c28f09053cb2fdabfd3bd6ee6aa8222ad3614309`.
- Linux x86_64 release archive checksum used by CI: `634709a5df3dcea0b6922ad6d48c426cfe92987f1457c4a13e678ab4915cf1ab`.
- The host is Linux x86_64 under WSL2, with Clang 21.1.8. Windows PowerShell 5.1 is reachable; this alone is not proof of a Windows Blood compiler or native application test.
- The 0.0.30 migration was applied with `blood rewrite --to 0.0.30 --from 0.0.28`. The only migration note was for `std.sys.Tty.prompt_no_echo`, which still receives the host descriptor 0 with the project's SystemStdio and Tty.Live layers. `blood check`, `blood lint`, and `blood test --all-reaching` pass.
- Blood's package model is one `package.blood`, with `workspace.blood` for multiple packages; it supports native `std.sys.Fs`, `std.sys.Process`, JSON, bytes, test layers, and package-level toolchain pinning. Exact presence in source is not proof that each required behavior is safe or portable. M0 probes must settle argv/stdin separation, streaming, cancellation, private files, hashing, atomic replacement, clocks, TOML/SQLite choice, and native target support before architecture relies on them.

The Blood skill states that `std.crypto` is unaudited and not for production. The user selected it for incremental SHA-256 in this experimental MVP, with GNU `md5sum` invoked directly through Blood only when publisher MD5 verification is needed. The 64 MiB `md5sum` probe passed through `std.sys.Process` on a path with spaces and Unicode. This is not a production safety claim; `md5sum` remains a Linux runtime dependency.

No Blood application code or live Humble request was run during this review.