# Changelog

All notable changes to the Sparrow crates. The crates are versioned together. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow [Semantic Versioning](https://semver.org/).

## [2.0.0] - Unreleased

### Upgrading from 1.0.0

Ten crates are now one package each, with their former child packages nested inside it. Names stay the same, so
only `with` clauses change: name the crate's package once, and keep any `use` clauses.

```ada
--  1.0.0
with Sparrow.Crypto.Passwords; use Sparrow.Crypto.Passwords;
with Sparrow.Crypto.Random;

--  2.0.0
with Sparrow.Crypto; use Sparrow.Crypto.Passwords;
```

| `with` | Gives |
|---|---|
| `Sparrow.IO` | `Addresses`, `Sockets`, `Events`, `Process` |
| `Sparrow.Http` | `Routers`, `Requests`, `Responses`, `Servers`, `Static`, `Compression`, `Ranges`, `Streams`, `Event_Streams`, `Websockets`, `Sessions`, `Bodies`, `Limits`, `Cors`, `Multipart`, `Log`, `Health`, `Spans`, `Parser`, `Http_2`, `Hpack`, `Frames`, `Route_Patterns`, `Multipart_Scanning`, `Session_Envelope`, `Identifiers` |
| `Sparrow.Crypto` | `Random`, `Hashes`, `Macs`, `Ciphers`, `Key_Derivation`, `Passwords`, `Public_Keys`, `Signatures` |
| `Sparrow.Json` | `Writers`, `Builders`, `Iteration` |
| `Sparrow.Jwt` | `Key_Sets` |
| `Sparrow.Postgres` | `Queries`, `Migrations` |
| `Sparrow.S3` | `Signatures` |
| `Sparrow.Sqlite` | `Migrations`, `Per_Worker` |
| `Sparrow.Templates` | `Bindings` (with `Add_Rows`), `Json_Data` |
| `Sparrow.Valkey` | `Sessions`, `Limits` |

`Sparrow.Tls` (in `sparrow_crypto`), `Sparrow.Logs`, `Sparrow.Metrics` and `Sparrow.Console` (in `sparrow_io`),
`Sparrow.Postgres_Wire` and `Sparrow.Valkey_Protocol` are still packages of their own, and the other crates are laid
out as before.

### Security

- `sparrow_http`: with `BEHIND_PROXY=on`, a client could choose the address it was known by when the proxy adds its
  own `X-Forwarded-For` line after the client's instead of extending it: the server read the first line. That let it
  evade per-client rate limits and falsify the access log. The last line is read now. 1.0.0 is affected.

### Added

- `sparrow_crypto`: `Sparrow.Proof_Of_Work`, a captcha without a third party: signed challenges the browser solves
  with SHA-256, each solution accepted once (spent in the `Stores.Bucket_Store` given to `To_Key`, such as
  `Http.Limits.Memory_Buckets` or the Valkey store).
- `sparrow_core`: `Encoding.Next_Line` reads text line by line (LF or CRLF), and `Encoding.Trimmed` strips blanks
  from the ends of a `UTF8_String`.
- `sparrow_io`: `Sparrow.Console`, `Put` and `Put_Line` for `UTF8_String`. `Ada.Text_IO` encodes such text a second
  time in programs compiled with `-gnatW8`, Alire's default.
- `sparrow_templates`:
  - `Failures` names each file `Load_Directory` could not load, with the line and the reason; `Error_Message` does
    the same for one template.
  - `Load_Directory (..., Reload => True)`, for development: edited templates show without a restart.
- `sparrow_http`: `Requests.Last_Header`, for headers that proxies repeat; `Compression.Eligible` and
  `Compression.Compressible_Response`.
- `sparrow_jwt`: `Key_Sets.Key_At`.
- `sparrow_postgres`: `Queries.On_Row`, for a `Result_Reader`.

### Changed

- **Breaking:** the packages listed above are nested, no longer child units.
- **Breaking:** `sparrow_http`: `Sparrow.Http.Hpack_Tables` is no longer part of the interface. `Connection_Id` and
  `Trace_Context` are subtypes of the private types in `Sparrow.Http.Identifiers`, which also has their parts.
  `Websockets.On_Open` and `On_Close` are no longer null procedures; they still do nothing unless overridden.
- `sparrow_http`: `Servers.Configuration.Workers` defaults to `Servers.Default_Workers`, twice the processors and
  at least 8, in place of 8, for handlers that wait on databases and other servers. Handlers that never block may
  run faster with fewer: set `WORKERS`.
- `sparrow_crypto`, `sparrow_postgres`: on macOS, OpenSSL and libpq are linked from Homebrew's `openssl` and `libpq`
  without setting `LIBRARY_PATH`. OpenSSL 4 is supported.
- Examples: `SITE_ROOT` names the folder each example serves its files from, and `RELOAD_TEMPLATES=on` reloads
  `todo_app` and `forum` templates for every page. `forum` asks for a proof of work before registering, starting a
  topic or replying, so those forms need JavaScript.
- Guides: `GETTING_STARTED.md` asks for `sparrow_http^2.0.0` and shows how to build against a clone of the
  repository. `SNIPPETS.md` has a spam check (proof of work) snippet; `GETTING_STARTED.md` covers `BEHIND_PROXY`
  and template reloading.
- Sources carry no comments except section headers. The crate READMEs describe each interface.
- More is proved in SPARK: the parser of stored password hashes, and the sizing of JSON request bodies. The key,
  JWKS, response compression, static file and Postgres value interfaces state their guarantees as contracts.

### Removed

- **Breaking:** `sparrow_valkey`: the types `Sessions.Valkey_Table` and `Limits.Valkey_Buckets`. `Sessions.Table` and
  `Limits.Buckets` return the `Sparrow.Stores` interfaces, as before.

## [1.0.0] - 2026-11-21

The first release: thirteen crates for web services in Ada 2022, on Linux, macOS and Windows with GNAT 13 or later.

### Added

- `sparrow_core`: byte buffers, checked conversions between bytes and `UTF8_String`, percent-decoding, RFC 3339 and
  HTTP dates, Base64, gzip compression, and the migration steps and store interfaces other crates share.
- `sparrow_io`: sockets over IPv4 and IPv6, readiness events (epoll, kqueue, WSAPoll), structured logging as text or
  JSON, and metrics in the Prometheus text format.
- `sparrow_http`: a non-blocking server and router.
  - HTTP/1.1, HTTP/2 and HTTPS; handlers on reactors, or on workers where they may block.
  - Static files with ranges and caching, gzip responses, streamed request bodies and multipart uploads.
  - Server-Sent Events and WebSockets.
  - Sessions in a sealed cookie or a server-side table, CSRF tokens, CORS and rate limits.
  - An access log, request ids, W3C trace context, and health and metrics routes.
- `sparrow_client`: outbound HTTP/1.1 and HTTPS, with certificates checked, time limits, and redirects followed only on
  request.
- `sparrow_json`: a reader that never allocates, with paths and request checks, and a streaming writer.
- `sparrow_templates`: Mustache templates with partials, over values set by hand, database rows or JSON.
- `sparrow_crypto`: OpenSSL 3.0 or later for hashes, HMAC, key derivation, stored passwords (Argon2id, or scrypt before
  OpenSSL 3.2), authenticated encryption, signatures, random bytes, and TLS 1.2 and 1.3.
- `sparrow_jwt`: JSON Web Tokens with HS256, and with RS256, ES256 and EdDSA using keys from a JWKS or PEM.
- `sparrow_sqlite`: statements, rows by name, migrations, and one connection per worker.
- `sparrow_postgres`: prepared statements with typed parameters, binary results, rows by name, pipelines and
  migrations, over libpq 16 or later.
- `sparrow_s3`: put, get, delete and presigned URLs for Amazon S3 and compatible stores.
- `sparrow_valkey`: a Valkey and Redis client, with sessions and rate limits that several servers share.
- `sparrow_open_telemetry`: trace export to OpenTelemetry collectors (OTLP over HTTP).
- SPARK proofs that the parsers and decoders of outside input are free of run-time errors, among them HTTP/1.1,
  HTTP/2, HPACK, WebSocket frames, multipart, JSON, HS256 tokens and the Postgres and Valkey replies.
- Eight example programs, and guides whose code is compiled: `GETTING_STARTED.md` and `SNIPPETS.md`.

[2.0.0]: https://github.com/michael-hardeman/sparrow/compare/1.0.0...main
[1.0.0]: https://github.com/michael-hardeman/sparrow/releases/tag/1.0.0
