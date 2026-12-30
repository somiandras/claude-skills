---
name: hurl
description: Conventions for HTTP requests and API tests with Hurl. Use when calling, testing or smoke-testing an HTTP/REST/GraphQL endpoint, or when hurl / .hurl files are mentioned.
---

# Hurl

Needs the `hurl` and `hurlfmt` CLIs, 8.0.0 or later
(<https://hurl.dev/docs/installation.html>).

Syntax that differs from older versions (checked on 8.1.0):

- Environment variables need the full prefix: `HURL_VARIABLE_base_url` sets
  `{{base_url}}`; `HURL_base_url` does not.
- `HURL_SECRET_<name>` sets `{{name}}` and masks that exact value in Hurl's
  logs only. It stays readable in the response body on stdout, `--json` output,
  response bodies stored by `--report-json`, and encoded forms (Basic auth).
- Generators: `{{newUuid}}`, `{{newDate}}`. Predicates: `isUuid`, `isIpv4`.

Conventions:

- Follow the repo's existing layout, else `hurl/<area>/<flow>.hurl`. One-off
  requests go in the temp directory, not the repo.
- Credentials come only from `HURL_SECRET_<name>`, never written into a command
  or file. If one is missing, ask the user to export it or run the command.
- When a request sends or returns a credential, run it with `--test` or
  `--no-output`, without `--json`, `--verbose` or `--very-verbose`. Mark
  captured tokens with `redact`; Hurl rejects such captures in verbose mode.
- In tests, give every request an `HTTP <status>` line and asserts on the fields
  that matter, and run them with `hurl --test`. Without a status line, a 500
  response passes.
- Confirm with the user before a request that changes data on a non-local
  environment.
- Never loosen an assert to make it pass; say whether the API or the test is
  wrong.
- Run `hurlfmt --in-place` on files you write.
