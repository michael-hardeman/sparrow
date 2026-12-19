# Changelog

All notable changes to the Sparrow crates. The crates are versioned together. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow [Semantic Versioning](https://semver.org/).

## [2.0.0] - Unreleased

### Upgrading from 1.0.0

Eight crates are now one package each, with their former child packages nested inside it. Names stay the same, so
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
| `Sparrow.Crypto` | `Random`, `Hashes`, `Macs`, `Ciphers`, `Key_Derivation`, `Passwords`, `Public_Keys`, `Signatures` |
| `Sparrow.Json` | `Writers`, `Builders`, `Iteration` |
| `Sparrow.Jwt` | `Key_Sets` |
| `Sparrow.Postgres` | `Queries`, `Migrations` |
| `Sparrow.S3` | `Signatures` |
| `Sparrow.Sqlite` | `Migrations`, `Per_Worker` |
| `Sparrow.Templates` | `Bindings` (with `Add_Rows`), `Json_Data` |
| `Sparrow.Valkey` | `Sessions`, `Limits` |

`Sparrow.Tls` (in `sparrow_crypto`), `Sparrow.Postgres_Wire` and `Sparrow.Valkey_Protocol` are still packages of
their own, and the other crates are laid out as before.

### Security

- `sparrow_http`: with `BEHIND_PROXY=on`, a client could choose the address it was known by when the proxy adds its
  own `X-Forwarded-For` line after the client's instead of extending it: the server read the first line. That let it
  evade per-client rate limits and falsify the access log. The last line is read now. 1.0.0 is affected.

### Added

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
