# Session input and HTTP transport

## Session input

`session.blood` keeps the stored-cookie parser strict and separates it from interactive normalization. Hidden TTY and bounded stdin accept a raw opaque value or one canonical `ory_session_<suffix>=<value>` pair. Auto mode treats a recognizable non-Ory pair as unsupported and requires `--input-format raw` for raw values containing `=`. Raw mode uses the documented default cookie name or a valid alternate supplied with `--cookie-name`; pair mode validates the name/value form. Input strips one terminal newline only, rejects outer or internal whitespace through cookie-octet validation, and enforces 4096 bytes on both input and canonical output. Headers, attributes, multiple cookies, control bytes and unsupported names fail without echoing input. Cookie values live in a linear byte buffer and input buffers are zeroized after parsing and on bounded-read failures.

Cookies are never accepted in argv or environment variables. An explicitly selected file backend stores them outside the archive, configuration, logs, and exports. The terminal input helper is wired to `auth login` and `auth update`; authenticated provider operations remain behind the central live gate. There is no browser credential discovery.

## Transport policy

`HttpRequest` and `HttpResponse` are shared by the fake and curl paths. `FakeTransport` returns a configured synthetic response only when method and URL match. `CurlTransport` invokes `curl` directly with an argv array. Its first option is `-q`; URL, headers, body, and session cookie are sent through the child's stdin as escaped curl configuration. The request URL and secret-bearing header values are absent from argv. Curl stderr and raw response headers are captured only in process memory and are never printed or returned as diagnostics.

The curl environment is reduced to `PATH`, optional system TLS certificate paths, and `LC_ALL=C`. Curl's default config and proxy environment are not used. TLS verification stays enabled. Timeouts and the response-size bound are explicit. Redirects are not followed automatically.

A policy has no allowed HTTPS hosts by default. HTTPS requests require an exact host entry and reject userinfo, fragments, and non-default ports. HTTP is accepted only for `127.0.0.1` with an explicit port and a test-only loopback policy. No CLI or config option can select that policy. A session cookie additionally requires a matching `session_host`; the same transport cannot forward it to a different CDN host. Cookie headers supplied as ordinary request headers are rejected.

The default request-start interval is ten seconds and uses the monotonic clock. The interval calculation is pure and covered with fake times. HTTP statuses are classified without treating errors as an empty response: 401 is authentication-required, 403 is access-denied, a redirect to a `/login` path is a login redirect, 429 is rate-limited, and 5xx is transient failure. Numeric `Retry-After` is parsed, but this milestone does not automatically retry or follow redirects. HTTP-date `Retry-After` is not implemented; callers must stop rather than retry early when the delay is not understood.


`session_client.blood` defines a gated GET to `https://www.humblebundle.com/api/auth/session-status`, sends `Accept: application/json`, and binds the session cookie to that exact HTTPS host. It classifies authenticated and anonymous JSON, 401, 403, 429 with a bounded numeric `Retry-After`, 5xx, login redirects, and unexpected protocol shapes. It never follows redirects or retries. The injectable fake transport exercises the status matrix and rejects cleartext or non-origin hosts. Provider access remains unverified in `provider_gate.blood`, so all broader provider operations stay closed. The dedicated auth-check path is permitted only with live enabled and recorded owner authorization, and it can issue only this fixed session-status request. CLI `auth test` is wired to that path, but no live credential or compatibility evidence exists. No Humble host has been contacted.

The regular `HttpResponse` body remains bounded textual metadata. `curl_download` writes file payloads directly to a private destination and captures response headers separately. The transfer and recovery rules are documented in [transfer.md](transfer.md). That transfer core is not yet wired to a CLI command.

## Evidence and scope

`transport_tests.blood` includes a synthetic loopback server that checks the cookie arrives from stdin and verifies the response is not echoed to stdout. Other cases cover fake responses, login redirects, auth-denial status, host and scheme policy, header/body injection, and fake-time pacing. `session_tests.blood` covers bounded cookie input, valid names and values, and rejection of control or multi-line input. Provider-gate tests prove `auth test` is rejected before credential-store access when live is disabled and prove the narrow session-status gate does not open broader provider access.

The curl transport was exercised only against loopback with synthetic secrets. No Humble host was contacted. The local runtime used curl 8.23.0 on Linux x86_64 under NixOS WSL2. No minimum curl version or other target is claimed by this evidence.
