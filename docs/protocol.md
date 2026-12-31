# Humble protocol observations and parser contract

## Provenance

Protocol observations are based on the pinned upstream review at commit `967311932649f06d6bb43e9fcecccd460341580c`. The reviewed source and design report a Next.js React Server Components payload. The fields below are observations from that revision, not a stable public API or evidence of provider authorization. No authenticated page, account data, signed URL, or live Humble response is used by this project.

## Observed shapes

| Area | Pinned-source observation | Parser treatment |
|---|---|---|
| Library page | `GET /home/library`; purchase records contain `id`, `title`, `itemType: "content-entitlement"`, and `href`. | Parse matching objects from JSON RSC rows. Require a root-relative `/home/library/<single-id>` href and use its ID, not the record's `id`, as the purchase ID. Conflicting duplicate IDs fail. |
| RSC chunks | HTML contains `self.__next_f.push([1, "..."])`; the string is JSON-escaped. Decoded payload consists of newline-delimited RSC rows such as `3:{...}`. | Decode the call array as JSON, join all type-1 strings in document order, and parse only rows whose content begins with a JSON object or array. No JavaScript is executed. Other row types are ignored. |
| Purchase detail | The page contains `productEntitlementId` and `userLibraryItem.entitlements.downloads`. | Require that structure. The route purchase ID and product entitlement ID are retained as separate values. |
| Downloadable book | DRM-free ebook entries use `type: "download_drm_free"`, an entitlement `id` and `title`, download groups with `key`, `platform`, and `downloadStruct`. | Include only `ebook` and `other` platform groups and file names ending in `.epub`, `.pdf`, or `.cbz`. Normalize accepted platforms to typed lowercase values. Other entitlement types, platforms, and file extensions are ignored. |
| File metadata | `downloadStruct` reports `name`, `fileSize`, `md5`, `sha1`, and `url.web`; the web value may be a bare file name. | Treat size as optional unsigned JSON integer. Normalize valid 32-hex or strict base64 MD5 to lowercase hex; accept optional 40-hex SHA-1. Require `url.web` to be a safe single file-name component, never a path or URL. |
| Newer bundles | The pinned design reports platform `other`, base64 MD5, and sometimes run-together titles. | Accept `other` only with a DRM-free entitlement and an allowed ebook extension. Preserve the supplied title without guessing a better one. |
| Availability | `unavailableAfter` is reported on book records. | Preserve only a valid RFC3339 timestamp string, including its timezone. Missing or null values remain unknown; malformed values fail closed. |

## Bounds and failure behavior

The parser refuses HTML over 8 MiB, joined RSC payloads over 4 MiB, more than 4096 push calls, more than 8192 JSON rows, a JSON row over 1 MiB, JSON nesting beyond 64 levels, or more than 4096 typed records. Malformed chunk literals, malformed JSON rows, duplicate critical fields, unsafe paths, invalid checksums, and conflicting duplicate records return typed protocol errors. A page without a type-1 RSC frame is not treated as an empty library.

The parser retains typed fields only. Raw page text and RSC payloads are not written to inventory, logs, or exports. These parsers do not make HTTP requests, parse authentication state, discover signed actions, or validate signed URLs.

## Assumptions and open protocol questions

- Only root-relative purchase hrefs of the form `/home/library/<id>` are accepted. Absolute links, queries, fragments, percent-encoded components, and nested paths fail closed.
- Pagination, alternate page layouts, and additional platform or file labels are not implemented. A changed page shape is a protocol error or a filtered item, not a reason to use the retired API.
- `fileSize` is expected to be a JSON integer when present. String sizes are rejected rather than guessed.
- The parser does not infer a title from a filename and does not infer format from the human-readable `downloadStruct.name`; format comes from the safe `url.web` file name.
- The parser itself asserts no CDN host allowlist or signed-URL mapping. The mock-only discovery, exact signing mapping, and policy gates live in `signing.blood` and `discovery.blood` (see [discovery.md](discovery.md)); live use remains behind the authorization gate.

## Synthetic fixtures

`protocol_tests.blood` constructs made-up HTML and RSC payloads at test time. IDs, titles, file names, checksums, and dates are synthetic. Cases cover split chunks, JSON escapes and Unicode, duplicate records, missing fields, unknown entitlement types, file/platform filtering, checksum normalization and rejection, unsafe file keys, malformed rows, and size/depth bounds. No captured or authenticated Humble data is present.
