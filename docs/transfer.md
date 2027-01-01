# Verified resumable transfers

## Scope

`transfer.blood` contains the transfer and recovery core for a single archive asset. `download plan ID` uses the existing planner offline, and `download status` reports committed local artifact verification. `download run ID` remains fail-closed at the provider gate; the private `transfer_download` entry point is not wired for live CLI execution because signing and download compatibility are unverified. No Humble host has been contacted. Current evidence is Linux x86_64 under NixOS WSL2 only.

Transfers are bounded to 4 GiB. Curl is invoked directly by the transport, with file output and response headers kept in a private transfer directory. Publisher MD5 checks use the Linux `md5sum` executable. SHA-256 uses Blood `std.crypto`, which remains unaudited and pre-alpha.

## State and recovery

The durable checkpoint is stored at `.humbleblood/transfers/<stable-asset-id>.json`. A per-asset hidden directory beside the destination contains the partial file, current response segment, and temporary headers. The directory is created with mode `0700`; transfer files are created with mode `0600`. The checkpoint is written durably before commit transitions.

A checkpoint binds the asset ID, relative destination, format, expected size, and normalized publisher MD5. A resumable partial also stores its byte count, incremental SHA-256, total size when known, and a strong quoted ETag or Last-Modified validator. Reconciliation hashes the recorded prefix before reuse. A short or tampered partial is discarded. Bytes written after the recorded checkpoint are truncated.

For a resumed request, the client sends `Range` and `If-Range`. A `206` is accepted only when its range starts at the recorded byte count, its total agrees with known size, the validator matches, and content encoding is identity. A `200` response replaces the old partial instead of appending to it. An interrupted `200` is preserved only when the server supplied a validator and advertised byte ranges. A `416` completes only when the stored partial is already the expected full size and its validator still matches. Otherwise the partial is removed and the transfer can restart.

The state path is `Planned`, `Transferring`, `Interrupted` or `Retryable`, `Verifying`, then `Committed`. Authentication failures, access denials, and redirects are blocked. Rate limiting is returned distinctly. Other HTTP failures remain retryable; automatic retry scheduling is not implemented.

## Commit ordering

Before a destination is committed, the transfer verifies the regular file, expected and reported size, format signature, and optional publisher MD5. It syncs the file, durably records `Verifying` with the final SHA-256, renames the partial to the destination and syncs the parent directory, updates the inventory, then durably records `Committed`.

On restart, `Verifying` is reconciled from either the partial or destination file. The final hash is checked before inventory mutation. Inventory updates are idempotent and can promote an existing matching local artifact to publisher-verified status without adding a duplicate. Integrity failures are recorded and the partial is moved to the private `mismatch` quarantine. They are never published at the destination.

## Validation

`transfer_tests.blood` uses synthetic files and HTTP metadata. It covers prefix reconciliation and tampering, fresh full responses, publisher MD5 and format gates, successful range resume, validator mismatch, cancellation with a validator-backed partial, completion from `416`, crash reconciliation before and after rename, inventory idempotence, simulated disk exhaustion during range append, unsafe traversal destinations, and checkpoint identity mismatch. Selected-download integration tests assert exact-asset signing and commit, offline skip of verified artifacts, and checksum-mismatch quarantine without publishing. The disk exhaustion test verifies that the last validated prefix remains intact. No test sends a request to Humble.

This milestone does not prove real-provider response compatibility, live signed-URL handling, automatic retry timing, Windows behavior, or any target beyond the tested Linux x86_64 environment.
