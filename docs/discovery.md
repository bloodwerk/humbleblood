# Mocked discovery and just-in-time signing

## Scope

`discovery.blood` and `signing.blood` connect gated discovery, scan safeguards, unique action resolution, and ephemeral signing against in-memory mock responses. No live operation is wired into the CLI, `backup` still fails closed without `--dry-run`, and no Humble host was contacted. Evidence is Linux x86_64 under NixOS WSL2 only.

## Gated discovery

Discovery is limited to the public same-origin script references already present in a fetched purchase page: paths under `/_next/static/chunks/` ending in `.js`, with safe characters, deduplicated and bounded to 64 paths. Scripts are fetched without the session cookie.

`signing.blood` scans those scripts for `createServerReference` declarations of the pinned `getSignedUrlsForEntitlements` action. The action ID must be a unique lowercase-hex reference of 40 to 120 characters; a missing reference fails closed and two distinct IDs are a protocol error. Duplicate declarations of one ID are accepted.

## Just-in-time signing

Signing resolves one entitlement at a time, just before its download. The request is a POST to the purchase page with `Next-Action`, `Accept: text/x-component`, and body `[["<entitlement-id>"]]`. It carries the session cookie only for the pinned session host; the signed CDN download is requested with `use_session: false` and never forwards the cookie.

The reply is parsed as bounded RSC rows. Exactly one top-level `ok` object is required: `ok: false` is a terminal denial, and incompatible, empty, or conflicting replies fail closed. Signed links are validated as an exact `signedUrls[machine][download_key][filename]` mapping where the machine name derives from the download key and platform. Selection never falls back to another file or URL, excludes torrent entries, and rejects ambiguous duplicates. URL and expiry are ephemeral: they are cached in memory per entitlement only until the reply expires (with a ten-minute refresh margin), are discarded after the run, and are never persisted or logged.

A reply that is not a signing reply, or an HTTP 404 from the signing endpoint, is treated as a stale redeployed action ID. The action is rediscovered once per run and the request retried with the new ID. A second stale reply fails closed, and no rediscovery is attempted after an authentication or access denial.

## Scan safeguards

`scan_library` fetches the bounded library page and each purchase page with hard request bounds (512 purchases, 8192 assets). Authentication failures, access denials, login redirects, and logged-out markers are terminal. A missing or unparsable purchase page marks the scan incomplete and is skipped; the library page itself must parse or the scan fails closed.

`apply_scan` writes discovered metadata into the schema-5 inventory (titles, platform, format, size, publisher MD5/SHA-1, deadline, availability) with one generation bump and journal-safe persistence. Identity changes create a new `~rN` revision; payload metadata refreshes in place. Incomplete scans never mark assets unavailable and report `incomplete_scan` state.

The disappearance guard mirrors the upstream removal policy: when a complete scan no longer lists previously known assets, more than ten disappearances or a purchase whose downloaded files all disappeared are held back entirely. Otherwise the affected assets are marked unavailable; local files are never deleted.

## Repeat backup without redundant download

`backup --dry-run` now plans from the cached inventory. A local artifact whose publisher MD5 matches the cached asset metadata and whose recorded integrity status is `PublisherVerified` plans as `SkipVerified`; a recorded integrity failure plans as `ReviewChanged`. The mocked backup flow therefore signs and downloads each missing asset once, and a repeat run with the refreshed inventory performs no signing and no downloads.

## Evidence

`signing_tests.blood` covers the signing matrix: unique, duplicated, ambiguous, and missing action references; valid nested mappings and torrent exclusion; denial, conflict, wrong-shape, and bad-expiry replies; exact selection with missing-file and ambiguous-file failures; request shape and parameter validation; cache expiry and clearing; and RFC3339 conversion with offsets.

`discovery_tests.blood` covers the mocked integration: a full scan signs once per entitlement, downloads through the real commit path with publisher MD5 verification, and a repeat run downloads nothing; signing denial and unapproved CDN hosts fail closed; a stale action is rediscovered once with the asserted new ID and a second stale reply stops the run; incomplete scans keep assets available; and the disappearance guard holds back whole purchased bundles and mass removals. All HTTP goes through the policy-checked mock provider, which records method, URL, session use, and `Next-Action` for assertion. No test contacts any network endpoint.
