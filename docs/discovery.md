# Mocked discovery and just-in-time signing

## Scope

`discovery.blood` and `signing.blood` now include a bounded library-action enumerator, scan safeguards, generic unique action resolution, and ephemeral signing, all covered with in-memory synthetic responses. The enumerator and signing are not wired to any live CLI operation. Offline library list/show/search/status and download plan/status read only cached state; normal `library sync`, `backup` without `--dry-run`, and `download run` stop at the provider gate. The owner reported successful session-status checks on 2027-01-01, but no library page, entitlement, action, signed URL, or CDN response has been requested. Evidence is Linux x86_64 under NixOS WSL2 only.

## Gated discovery

Script references are taken only from same-origin pages. Absolute and protocol-relative external origins are rejected. Accepted paths are restricted to `/_next/static/chunks/*.js` with safe characters, deduplicated and bounded to 63 entries; scripts are fetched without the session cookie, with a 4 MiB per-script and 8 MiB aggregate byte limit. Action discovery is by exact server-action name. Missing or distinct action IDs fail closed.

`signing.blood` scans those scripts for `createServerReference` declarations of the named `getSignedUrlsForEntitlements` action. The action ID must be a unique lowercase-hex reference of 40 to 120 characters; a missing reference fails closed and two distinct IDs are a protocol error. Duplicate declarations of one ID are accepted.

## Bounded library action enumeration

`flow_enumerate_library` starts with a fixed-origin `GET /home/library`, fetches the referenced scripts without the cookie, and resolves `filterUserLibrary` by action name. It posts the observed one-based page form to the same path with `Next-Action`, `Accept: text/x-component`, a fixed multipart boundary, and the fields documented in [protocol.md](protocol.md). The list action does not send `Next-Router-State-Tree`. Multipart CRLF is accepted only as paired body framing and escaped before being written to curl's stdin configuration.

Each page is limited to 100 items; each pass is capped at 1000 pages and requests are serial. Duplicate entitlement IDs are deduplicated only when their typed metadata agrees. If overlap leaves the list short, one reread is allowed. A capped or still-short result is incomplete. A 404 refreshes the action ID at most once; denials, redirects, malformed RSC rows, cycles, changed pagination totals, or a second stale ID stop the operation. Entitlement IDs and titles are returned only in-memory, not rendered or logged.

## Just-in-time signing

Signing resolves one entitlement at a time, just before its download. The request is a POST to the purchase page with `Next-Action`, `Accept: text/x-component`, and body `[["<entitlement-id>"]]`. It carries the session cookie only for the pinned session host; the signed CDN download is requested with `use_session: false` and never forwards the cookie.

The reply is parsed as bounded RSC rows. Exactly one top-level `ok` object is required: `ok: false` is a terminal denial, and incompatible, empty, or conflicting replies fail closed. Signed links are validated as an exact `signedUrls[machine][download_key][filename]` mapping where the machine name derives from the download key and platform. Selection never falls back to another file or URL, excludes torrent entries, and rejects ambiguous duplicates. URL and expiry are ephemeral: they are cached in memory per entitlement only until the reply expires (with a ten-minute refresh margin), are discarded after the run, and are never persisted or logged.

Only an HTTP 404 with no denial or logged-out marker is treated as a stale signing action. The code refetches the same purchase page, rediscovers the named action from its current same-origin scripts once, and requires a changed action ID before retrying. A second 404, explicit denial, logged-out marker, malformed successful reply, or schema mismatch is terminal; none triggers rediscovery.

## Live wire verification pending

The synthetic signing request currently uses the purchase-page path `/home/library/<purchase-id>` and omits `Next-Router-State-Tree`. The implementation brief also describes `/home/library/content/<entitlement-id>` with router state. Neither shape has been verified against live provider data. Keep signing and download operations gated until the owner records the end-of-implementation read-only test; adjust the request only from that evidence.

## Scan safeguards

`scan_library` fetches the bounded library page and each purchase page with hard request bounds (512 purchases, 8192 assets). Authentication failures, access denials, login redirects, and logged-out markers are terminal. A missing or unparsable purchase page marks the scan incomplete and is skipped; the library page itself must parse or the scan fails closed.

`apply_scan` writes discovered metadata into the schema-6 inventory (titles, platform, format, size, publisher MD5/SHA-1, deadline, availability) with one generation bump and journal-safe persistence. Identity changes create a new `~rN` revision; payload metadata refreshes in place. Incomplete scans never mark assets unavailable and report `incomplete_scan` state.

The disappearance guard mirrors the upstream removal policy: when a complete scan no longer lists previously known assets, more than ten disappearances or a purchase whose downloaded files all disappeared are held back entirely. Otherwise the affected assets are marked unavailable; local files are never deleted.

## Repeat backup without redundant download

`backup --dry-run` now plans from the cached inventory. A local artifact whose publisher MD5 matches the cached asset metadata and whose recorded integrity status is `PublisherVerified` plans as `SkipVerified`; a recorded integrity failure plans as `ReviewChanged`. The mocked backup flow therefore signs and downloads each missing asset once, and a repeat run with the refreshed inventory performs no signing and no downloads.

## Evidence

`signing_tests.blood` covers the signing matrix: unique, duplicated, ambiguous, and missing action references; valid nested mappings and torrent exclusion; denial, conflict, wrong-shape, and bad-expiry replies; exact selection with missing-file and ambiguous-file failures; request shape and parameter validation; cache expiry and clearing; and RFC3339 conversion with offsets.

`discovery_tests.blood` covers the mocked integration: a full scan signs once per entitlement, downloads through the real commit path with publisher MD5 verification, and a repeat run downloads nothing; signing denial and unapproved CDN hosts fail closed; a stale signing action is rediscovered once with the asserted new ID and a second stale reply stops; incomplete scans keep assets available; and the disappearance guard holds back whole purchased bundles and mass removals. The library enumerator tests assert multipart form fields, serial page progression, duplicate-driven one-time rereading, stale action refresh/stop limits, page-cap incompleteness, external-script rejection, and the aggregate script byte budget. Selected-asset tests assert one-asset signing and commit, offline skip of verified artifacts, and checksum-mismatch quarantine without publishing. All HTTP goes through the policy-checked mock provider, which records method, URL, session use, and action ID for assertion. No test contacts any network endpoint.
