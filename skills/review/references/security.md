# Security review

Scope: a named change, area, or whole repo. Report only; do not edit unless asked. Use the standard report format from `references/shared/review-standards.md` (`Must fix / Should fix / Nice to have`, numbered), with each finding giving location, concrete exploit path, smallest fix, and what happens if skipped.

## 1. Map the attack surface

Identify what is worth protecting and how it is reached:

- assets and sensitive data (credentials, tokens, PII, money, admin actions);
- actors and what each controls (anonymous user, logged-in user, tenant, admin, operator);
- trust boundaries and entry points (HTTP/RPC, CLI, queue/job, file upload, webhooks, config, environment);
- authentication/session mechanism, data stores, external integrations, deployment and logging paths.

Read the connected code: handlers, middleware, authorization checks, data access, callers. State what you did not read.

## 2. Check by category

- **Secrets and credentials**: hardcoded keys/tokens/passwords, secrets in logs/errors/URLs, secrets in config files or defaults, default credentials, weak token generation.
- **Authentication and sessions**: missing or bypassable auth, session fixation, weak cookie flags, missing expiry/logout invalidation, unsafe token comparison.
- **Authorization and isolation**: IDOR, missing ownership or tenant checks, privilege escalation, admin paths reachable by normal users, mass assignment of privileged fields.
- **Input and injection**: SQL/NoSQL/command/template/header injection, XSS, SSRF, unsafe deserialization, path traversal, unrestricted file upload, open redirect.
- **Data protection**: sensitive data returned unnecessarily, PII in logs/caches, missing encryption where required, secrets exposed in error messages or stack traces.
- **Crypto and randomness**: weak hash/cipher choices, non-cryptographic RNG for tokens, custom crypto, insecure key storage.
- **Filesystem and process**: unrestricted read/write, temp-file races, permissive file modes, shell invocation with untrusted input.
- **Resource limits and failure modes**: unbounded input, regex/complexity DoS, missing rate limits on auth or expensive endpoints, fail-open error handling, swallowed security errors.
- **Dependencies and supply chain**: risky dependency handling visible in the diff (new packages, install scripts, lockfile changes); note tooling you could not run.

Skip anything already enforced by project tooling; say what tooling ran.

## 3. Verify before reporting

- Trace the path in the actual source and quote file/line evidence. Confirm whether validation or authorization exists upstream.
- Every finding needs a concrete case: who sends what input, through which path, and what they gain or break.
- Name assumptions when exploitability depends on configuration or deployment.
- Do not report style, generic hardening lists, or theoretical worries without a concrete case. If an exposed secret is confirmed, treat it as compromised: rotate it and remove it from history.

## 4. Output

Order findings by exploitability and impact. End with a one-line verdict and `Not checked:` listing unreviewed areas and security tooling not run. If nothing concrete was found, say so in one line and list what was reviewed.
