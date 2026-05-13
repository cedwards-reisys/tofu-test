# Policy examples

Copy these into `policies/aws.rego` (or new `.rego` files under `policies/`)
and adapt to your org. They're commented out so conftest won't run them by
default.

Each example documents:
- **What it enforces** — the invariant
- **Why** — the business or compliance driver
- **How to apply** — when to enable, caveats

Most of these overlap partially with Checkov rules; prefer Checkov where it
already covers the concern and use these for org-specific patterns Checkov
can't express (tag schemas, cost-center allowlists, naming conventions).
