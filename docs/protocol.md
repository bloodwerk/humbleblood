# Humble protocol observations and parser contract

## Provenance

Protocol observations in this document were independently reviewed against the public `janisc/hylly` repository at commit `1e16a2cc60d63baa2ba63edd3f2446222b65c161`, retrieved 2027-01-01. The previously cited `967311932649f06d6bb43e9fcecccd460341580c` is not present in the repository and is no longer treated as a valid pin. Hylly is AGPL-3.0; this MIT project uses only high-level interoperability observations and copies no implementation. The fields below are not a stable public API or evidence of provider authorization. No live library/purchase page, account data, signed URL, or signing response has been used by these parsers; the owner-reported live evidence is limited to session-status checks.

## Observed shapes

| Area | Reviewed-source observation | Parser treatment |
|---|---|---|
| Library HTML | `GET /home/library` supplies same-origin Next.js script paths. The page itself may contain ordinary library RSC rows with purchase records. | The existing page parser remains bounded and accepts only root-relative `/home/library/<single-id>` purchase hrefs. The newer list enumerator separately uses the named server action below. |
| Library list action | The action is named `filterUserLibrary` and its ID is discovered by name in fetched `/_next/static/chunks/*.js` scripts. It posts to `/home/library` with `Next-Action`, `Accept: text/x-component`, and multipart form data. The observed fields are `_1_requestId`, `_1_query`, `_1_sort`, `_1_cursor`, `_1_page`, `_1_limit`, `_1_hideRevealed`, `_1_hideExpired`, `_1_dateExpires`, and `0` with the prior-state JSON. Page size is 100; cursor is 100 times the one-based page number. | `discovery.blood` builds only these fixed-origin, fixed-shape requests. It sends no router-state header for this list action, limits each pass to 1000 pages, reads serially, retries a stale 404 action once after fresh script discovery, and makes at most one bounded reread when duplicated IDs leave an incomplete list. |
| RSC chunks | HTML contains `self.__next_f.push([1, "..."])`; the string is JSON-escaped. Decoded payload consists of newline-delimited RSC rows such as `3:{...}`. | Decode the call array as JSON, join all type-1 strings in document order, and parse JSON rows. No JavaScript is executed. Other row types in page HTML are ignored. |
| Action RSC rows | An action reply uses direct `<id>:<JSON>` rows. Row `0` points at the answer through `a`, commonly `$@1`. References use `$<id>` or `$@<id>` with optional object/list paths; `$$` escapes a leading dollar, `$undefined` means no value, `$D...` is a date, and `T<length>,<text>` carries a UTF-8 byte length that can include line ends. | Parse action rows under byte, row-count, row-size and depth bounds. Resolve only bounded row references, reject missing or duplicate IDs, malformed lengths, cycles, and error rows, then validate the typed pagination and entitlement fields. |
| Purchase detail | The page contains `productEntitlementId` and `userLibraryItem.entitlements.downloads`. | Require that structure. The route purchase ID and product entitlement ID are retained as separate values. |
| Downloadable book | DRM-free ebook entries use `type: "download_drm_free"`, an entitlement `id` and `title`, download groups with `key`, `platform`, and `downloadStruct`. | Include only `ebook` and `other` platform groups and file names ending in `.epub`, `.pdf`, or `.cbz`. Normalize accepted platforms to typed lowercase values. Other entitlement types, platforms, and file extensions are ignored. |
| File metadata | `downloadStruct` reports `name`, `fileSize`, `md5`, `sha1`, and `url.web`; the web value may be a bare file name. | Treat size as optional unsigned JSON integer. Normalize valid 32-hex or strict base64 MD5 to lowercase hex; accept optional 40-hex SHA-1. Require `url.web` to be a safe single file-name component, never a path or URL. |
| Newer bundles | The reviewed design reports platform `other`, base64 MD5, and sometimes run-together titles. | Accept `other` only with a DRM-free entitlement and an allowed ebook extension. Preserve the supplied title without guessing a better one. |
| Availability | `unavailableAfter` is reported on book records. | Preserve only a valid RFC3339 timestamp string, including its timezone. Missing or null values remain unknown; malformed values fail closed. |

## Bounds and failure behavior

The page parser refuses HTML over 8 MiB, joined RSC payloads over 4 MiB, more than 4096 push calls, more than 8192 JSON rows, a JSON row over 1 MiB, JSON nesting beyond 64 levels, or more than 4096 typed records. The action parser separately caps direct RSC replies at 4 MiB and reference-expansion work at 4 MiB, 8192 unique rows, 1 MiB per JSON row, 699,050 bytes per text row, 64 levels, 100 items per page, and 1000 pages per pass. It validates UTF-8 byte lengths for text rows, rejects malformed framing, duplicate IDs, missing references, cycles and error rows, and makes at most one reread after duplicate overlap. A capped or short list is incomplete and is never treated as an empty library. Malformed chunk literals, malformed JSON rows, duplicate critical fields, unsafe paths, invalid checksums, and conflicting duplicate records return typed protocol errors.

`protocol.blood` retains typed fields only. Raw page text, RSC payloads, and action bodies are not written to inventory, logs, or exports. The action enumerator in `discovery.blood` is covered by synthetic responses only; it has not been run against the live library route. Session-status success does not verify this format.

## Assumptions and open protocol questions

- Only root-relative purchase hrefs of the form `/home/library/<id>` are accepted. Absolute links, queries, fragments, percent-encoded components, and nested paths fail closed.
- `filterUserLibrary` and its multipart schema are observations from the reviewed upstream revision, not a provider contract. The action ID is discovered per run; one 404-triggered refresh is allowed, and a second stale ID stops.
- Enumeration is serial and capped at 1000 pages per pass with one bounded reread for a duplicate-shifted incomplete result. Any remaining short list stays incomplete, so it cannot mark inventory unavailable.
- The action form and decoder have synthetic regression evidence only. No library page or action request has been made live, so compatibility remains unverified.
- `fileSize` is expected to be a JSON integer when present. String sizes are rejected rather than guessed.
- The parser does not infer a title from a filename and does not infer format from the human-readable `downloadStruct.name`; format comes from the safe `url.web` file name.
- The parser itself asserts no CDN host allowlist or signed-URL mapping. The mock-only discovery, exact signing mapping, and policy gates live in `signing.blood` and `discovery.blood` (see [discovery.md](discovery.md)); live use remains behind the authorization gate.

## Synthetic fixtures

`protocol_tests.blood` constructs made-up HTML and RSC payloads at test time. IDs, titles, file names, checksums, and dates are synthetic. Cases cover split chunks, JSON escapes and Unicode, duplicate records, missing fields, unknown entitlement types, file/platform filtering, checksum normalization and rejection, unsafe file keys, malformed rows, and size/depth bounds. No captured or authenticated Humble data is present.
