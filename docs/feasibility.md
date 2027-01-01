# M0 feasibility gate

Scope is user-approved Linux x64 only, tested on NixOS WSL2. Native Windows x64, Linux ARM64, and Android/Termux are out of MVP scope. The Linux M0 probes pass, including the selected experimental SHA-256 and MD5 path. Blood std.crypto remains unaudited and not for production. The accepted Taskledger plan-v1 still contains both-target criteria that need reconciliation or waiver before final validation. M1 offline CLI and archive initialization are now in progress.

## Pinned toolchain and local setup

The project uses the owner-approved Blood v0.0.30, migrated from the original v0.0.28 baseline. The version, installed binary digest, and verified Linux release archive checksum are recorded in [reference.md](reference.md). The probe package pins `toolchain: "0.0.30"` in `probes/package.blood`.

The tested host is NixOS 26.05 (Yarara) on WSL2, Linux x86_64, kernel `6.18.33.2-microsoft-standard-WSL2`. Installed tools were:

- Blood 0.0.30, executable under `/nix/store`, reporting `blood 0.0.30 (#b47e811c, store vintage #0a10e4f8)`.
- Nix 2.34.9.
- Clang 21.1.8, target `x86_64-unknown-linux-gnu`, through the Nix clang wrapper.
- GNU ld 2.46.
- curl 8.23.0.
- Python 3.13.18, used only for the loopback mock server.

`blood toolchain list` reports `no toolchains installed`. The installed compiler nevertheless passed `blood check`, `blood test`, and `blood build` for the pinned probe package. The built probe is an ELF x86_64 executable whose interpreter and `libc.so.6` resolve into the Nix store at glibc 2.42. Do not assume the executable or the upstream release archive runs unchanged outside this NixOS environment.

This checkout has no `flake.nix` or `shell.nix`. The documented local setup is to use the Nix-managed Blood v0.0.30 and make the listed Clang, curl, and Python commands available on `PATH`, then run the commands below from `probes/`. This is a version-checked setup description, not a portable pinned dev shell. A pinned development shell belongs in later packaging work.

The installed compiler's `blood --help` and `blood build --help` were checked. The latter exposes `--target`; the compiler lists `windows-x64`, `linux-arm64`, and `android-arm64` as target names. Package commands used here are `blood check`, `blood test`, and `blood build`.

## Linux x64 probe results

The same probe package was checked, tested, built, and run natively:

```text
cd probes
blood check
BLOOD_NO_VERDICT_CACHE=1 blood test
blood lint
blood build
./probes
```

Taskledger check `check-0077` recorded `blood check` success, all 12 tests passing without verdict-cache reuse, zero lint findings, a successful native build, and the executable output `humbleblood Blood feasibility probes`. The executable uses the native monotonic clock around a real 5 ms sleep and measured 6 ms elapsed. The 64 MiB direct `md5sum` probe also passed. The package only contains feasibility probes. No application downloader code was written.

The passing probes cover:

- Derived CLI argument parsing, typed records, and typed error propagation.
- Nested JSON and Unicode, plus strict base64 decoding and rejection of noncanonical padding bits.
- Linux path handling with spaces and non-ASCII characters.
- `Fs.write_atomic` replacement plus POSIX private directory mode `0700` and temporary file mode `0600`.
- A 64 MiB synthetic file written in 64 KiB blocks and read with a reusable 4 KiB buffer. Incremental `std.crypto.Sha256` matches an independent digest; the reader buffer stays at most 4 KiB and heap growth inside the read/hash loop at most 4 KiB. The same file is hashed with direct `md5sum --binary -- <path>` through `std.sys.Process`, using a path with spaces and Unicode. The probe checks status, expected MD5, empty stderr, and Blood-side heap growth under 512 KiB.
- The one-shot `std.crypto.md5` API matches the known `hello` vector. The selected full-file MD5 path uses `md5sum` when a publisher MD5 is present.
- A deterministic `std.sys.Clock.Test` sleep test, plus a native executable that uses the monotonic clock around a real 5 ms sleep.
- Direct child execution through `std.sys.Process`, separate stdout and stderr capture, and both zero and nonzero exit status.
- Curl config input through child stdin. The config is not placed in argv.
- A loopback-only HTTP test using a Python standard-library mock bound to `127.0.0.1`. The curl child receives the header through `--config -` on stdin. The test checks its argv contains no synthetic secret, the mock accepts every visible ASCII character plus an internal space, and the output is only `ok200` with empty stderr. The config encoder escapes quotes and backslashes. Control bytes, NUL, non-ASCII bytes, and leading or trailing spaces are rejected. The mock suppresses request logs. No external URL was contacted.
- Cancellation of a 30-second child with `PipeChild.abort`, followed by a PID-gone check.

The Python server is test-only. Application transport remains the direct Blood process API invoking curl without a shell. The synthetic secret is not printed in test output, curl argv, or mock logs.

The `std.crypto.md5` API is one-shot and is not used for full-file MD5. The user selected incremental `std.crypto.Sha256` plus direct `md5sum` invocation when publisher MD5 verification is needed. The Blood skill states that `std.crypto` is unaudited and not for production, so SHA-256 use is an experimental MVP choice only. Do not claim production safety.

`md5sum` is selected for publisher MD5 checks and was found in GNU coreutils 9.11 on the tested host (check `check-0069`). Its direct Blood process probe passed in `check-0077`. The application must invoke it without a shell, pass the path as a separate argument, parse only the digest, and avoid logging the output path. `sha256sum` is not used by this design.

SQLite was not probed because it is optional and the accepted plan selects a JSON inventory. It remains deferred rather than a runtime dependency.

## Windows x64 out of MVP scope

The user approved narrowing this MVP to Linux x64 under NixOS WSL2; the implementation deviation is recorded on Taskledger run `run-0002`. Native Windows is no longer an MVP target. No Windows Blood executable or native compiler/linker/SDK is available here, so no Windows tests were run. Retain the findings below only as future-target limitations.

A cross-target attempt from WSL is not a native Windows test. `blood build --target windows-x64` failed in the Nix-wrapped compiler with `clang: error: unsupported option '-fPIC' for target 'x86_64-pc-windows-msvc'`. No Windows binary was produced, and no Windows tests ran. Windows paths with spaces and Unicode, process cancellation, curl stdin isolation, and ACL behavior remain unverified.

At Blood v0.0.28 (the original M0 review), `Fs.create_dir_mode` called `win_mkdir` on Windows and did not apply the requested POSIX mode; this was not re-verified on v0.0.30. The Linux probe's `0700` result therefore does not establish a private Windows directory. No Windows ACL verification was possible. Keep credentials session-only and do not claim Windows private-file guarantees until a native probe verifies the inherited or explicitly set ACLs.

## ARM64 investigations

Linux ARM64 is a distinct, unverified target. `blood build --target linux-arm64` reached the host linker, which failed with `unrecognised emulation mode: aarch64linux`; the installed GNU ld supports only x86 emulations. No ARM64 runtime or emulator is installed, so no Linux ARM64 support is claimed.

Android ARM64 is also unverified. The LLVM triple `aarch64-linux-android21` is not a recognized Blood target name. The supported alias `android-arm64` was attempted and refused because no complete Android NDK was found. Blood requires NDK Clang, `ld.lld`, sysroot headers, and API 28 `crtbegin_so.o`, provided through `ANDROID_NDK_HOME` or `ANDROID_HOME`. No NDK is installed. Android cross-compilation would not establish Termux compatibility; Termux was not tested.

## Gate decision

The M0 technical probe gate is complete for the user-approved Linux x64 experimental scope. Windows x64, Linux ARM64, and Android/Termux are out of MVP scope under the deviation on Taskledger run `run-0002`. The accepted plan-v1 still contains both-target wording; reconcile or waive those portions before final validation. The selected SHA-256 implementation is not production-safe because Blood `std.crypto` is unaudited. Probe evidence applies only to the tested NixOS WSL2 host, and no production safety claim is made.
