# Humbleblood v0.2.0 implementation decisions

## M0 baseline

- Checkout HEAD before implementation: `592812a298cce98040dafa5c761f8a94e4ca27395a63278e33652e802796ed60`.
- The supplied implementation brief and its `Zone.Identifier` were the only pre-existing dirty paths. Do not remove or rewrite either user-provided file.
- Toolchain: Blood 0.0.28 (`#de7e0ab5`, store vintage `#b6a0044a`).
- Baseline checks: `blood check`, `blood lint` (0 findings), `blood test --all-reaching` (66/66 passed), release build, `scripts/netns-test.sh`, `scripts/package.sh` (v0.1.0), and `scripts/smoke.sh` all exited 0. Taskledger checks: `check-0001` through `check-0007`.
- At the M0 baseline, no Humble/provider access was attempted and live access was disabled and unauthorized.

## M0 capability probes

- Blood 0.0.28 supports nested namespaces in `src/<namespace>/<subnamespace>/<file>.blood`. The temporary `/tmp/hb-layout-probe` used package `src: "src"`, `humbleblood.main`, and `humbleblood.core.values`; check, zero-warning lint, one discovered/reached test, build and execution passed (`check-0008`, `check-0013` through `check-0018`). Test files were discovered beside the module as `main_tests.blood`.
- Standard-library directory descriptors expose no-follow directory traversal (`DirFd.open_dir_nofollow` and `open_dir_at_nofollow`), descriptor-relative opens, rename/unlink, `fstatat`, ownership/mode inspection helpers, and directory sync. File creation via descriptor-relative `open_at_bytes` does not add `O_NOFOLLOW`; code must include and verify the Linux `O_NOFOLLOW` flag explicitly. This establishes API feasibility only, not a credential backend security result. Probe tests still must verify ownership, modes, symlinks, replacement, cleanup and native filesystem policy before enabling storage.
- A Secret Service daemon and `secret-tool` are present on this host. No keyring item was read, written or inspected. The CLI help does not establish a safe stdin-only secret lifecycle, and a disposable keyring service was not available for integration testing. Do not select or claim a keyring backend based on host presence alone.
- Backend decision: implement only an explicit opt-in protected native-file backend if descriptor-relative no-follow creation, private directory/file modes, ownership checks, atomic rotation and cleanup all pass synthetic tests. Never silently fall back. Until then, keep session-only use. Reject storage paths whose native/trusted filesystem status cannot be established.

## M1 source and settings

- M1 moved the existing 20 application and sibling test files with `git mv` under `src/humbleblood`, changed the package source root to `src`, and retained the entry point, Blood pin, dependency lock, CI root commands and runtime behavior.
- Blood check and zero-warning lint pass. The all-reaching suite discovers 68 tests, all pass; release build passes (`check-0051` through `check-0057`): uncached tests 68/68, zero lint findings, release build, network namespace gate, package and compiler-free smoke all pass. Runtime init verifies explicit config/archive paths, atomic config mode `0600`, idempotent no-overwrite, and invalid concurrency exit 2 (`check-0050`).
- Extracted typed CLI argument definitions and TOML settings into nested namespaces. Defaults keep live access false, keyring selected with file fallback disabled, concurrency 1, verification enabled and request interval at least 10 seconds. Invalid types, formats, intervals, concurrency and disabled verification fail as input errors.
- No command was added that contacts the provider. The release version remains 0.1.0 until the M6 release gate.


## M2 credential backend probe

- Implemented an explicitly selected Linux file backend in `src/humbleblood/auth/credential_store.blood`. It uses descriptor-relative no-follow traversal, effective-user ownership checks, a private `0700` credential directory, exact `0600` regular credential and lock files, hard-link rejection, a 4 KiB bounded read, advisory locking, synced temporary writes, atomic rename, and directory sync. The backend accepts only ext-family filesystem magic `0xef53`; other or unknown filesystems fail closed. This is intentionally narrower than general Linux support.
- `package.blood` declares `ffi: Ffi {}` only to permit Blood's `std.os.Libc` wrappers. No project-defined C symbols or external FFI libraries are declared. Live network access remains independently disabled.
- Synthetic backend tests cover file save/load, private directory and file modes, symlink and hard-link rejection, mismatched-owner metadata predicates, backend-unavailable keyring behavior without opening the real keyring, session-only status, idempotent deletion, rejected replacement preserving the previous file, and successful rotation. `scripts/auth-lifecycle-test.sh` verified separate-process login, update, status, logout, malformed-input preservation, hidden terminal input, unavailable-keyring refusal, and blocked auth test without exposing synthetic canaries (`check-0113`). Blood check passed (`check-0120`), the uncached full suite passed 77/77 (`check-0121`), package build passed (`check-0123`), and compiler-free package smoke passed (`check-0124`). Lint still reports only the two exports reserved for the later provider slice, `load_file` and `clear_session_cookie` (`check-0122`). No real credential or keyring item was used.
- Test harness deviation: an initial PTY wrapper did not propagate `XDG_CONFIG_HOME` into its child and wrote the synthetic fixture through the default credential path. The user confirmed no real cookie had been entered. The synthetic file was removed. The store loaded the prior file into memory during replacement, but its contents were not printed or logged. The test now pins both `HOME` and `XDG_CONFIG_HOME` inside the child. The corrected test passed (`check-0113`).
- Keyring storage remains unavailable, never a fallback. File storage is only usable when explicitly selected; session-only mode remains available. The file backend stores plaintext and provides filesystem access control, not encryption.

## Pending gates
M5 owner authorization is recorded. On 2027-01-01 the owner reported successful P0 `auth login --verify` and `auth test` session-status checks. The fixed session-status client is narrowly gated by explicit `network.live_enabled` plus owner authorization. The P1 library action enumerator and RSC decoder have synthetic coverage only; no live library request has been made, and broad provider access remains unresolved. Retain the Blood `std.crypto` security caveat and report native filesystem limits.

## M5 authorization decision

- The owner explicitly authorized bounded live validation (option 1) in the harness on 2026-12-31. This is the separately recorded owner authorization required before any provider contact.
- Agreed scope: `auth test`, then a bounded read-only library sync, then at most one small purchased-ebook transfer, then a repeat-backup check. Request budget is small and serial (no concurrency). Test asset is the owner's smallest purchased DRM-free ebook.
- Stop conditions: stop immediately on any denial (401/403/login redirect/logged-out marker), challenge, CAPTCHA/MFA, rate-limit, protocol/schema mismatch, unexpected host, or TLS failure. No retries around denials, no challenge solving, no account mutation. Signed URLs and expiry stay in memory only.
- Evidence rule: record only safe summaries and counts. No secret, cookie, signed URL, raw authenticated response, or account metadata appears in artifacts, journals, logs, or exports.
- Interface caveat: wire-format observations are based on the public `janisc/hylly` repository at commit `1e16a2cc60d63baa2ba63edd3f2446222b65c161`, not a stable or provider-permitted interface. The previously cited `967311932649f06d6bb43e9fcecccd460341580c` cannot be resolved and is not a valid pin. No upstream code was copied. The run will stop on any shape mismatch and report it rather than work around it.
- Status: the initial record was blocked before execution because no session credential was stored (`credentials/session.cookie` was absent). The P0 session-status client and `auth login --verify`/`auth test` are implemented with synthetic coverage. On 2027-01-01, the owner reported that `./humbleblood auth login --verify` returned `Session authenticated. Credential stored locally.` and that `./humbleblood auth test` returned `Humble session authenticated.` These are redacted P0 status results; no cookie or raw response was recorded. Agent-side follow-up using an assumed XDG path did not reach the network. The session-status gate is now verified; library and download formats remain unverified. The broader provider gate remains closed pending separate format evidence.
