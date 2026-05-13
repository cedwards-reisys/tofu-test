# Future work

Items surfaced during four parallel domain reviews (security, devops,
platform-engineering, solutions-architect) that were intentionally deferred.
Ordered by severity within each bucket. Each item is actionable — pick up as
org need dictates.

Context: the initial implementation landed CRITICAL + HIGH + selected MEDIUM
fixes. The items below are MEDIUM-or-below or cross-cutting concerns that
require larger decisions (ownership, governance, tooling commitments).

---

## Security hardening (deferred)

| ID | Item | Why deferred | Effort |
|---|---|---|---|
| SEC-1 | Pin GitHub Actions to commit SHAs + add Dependabot | Needs Dependabot configuration + org decision on update cadence | S |
| SEC-2 | Moto server bind to `127.0.0.1` by default | Breaks multi-container compose scenarios; needs docs refresh | XS |
| SEC-3 | Non-root container USER | Requires host uid/gid coordination in CI; breaks `docker run -v $PWD` on some runners unless mount perms are handled | S |
| SEC-4 | Quote `${IMAGE}` in all Jenkinsfile `sh` blocks | Small hygiene fix | XS |
| SEC-5 | Add comment block explaining hardcoded `test`/`test` credentials are Moto-only | Cosmetic, but helps auditors | XS |
| SEC-6 | `diff -u` output bounded to 500 lines in `plan-snapshot.sh` | Nice-to-have for very large plans | XS |
| SEC-7 | `start-moto.sh` PID race — `flock` or equivalent | Not observed in practice; CI usage is serial | XS |
| SEC-8 | Remove `\|\| true` on SARIF upload; use `continue-on-error` | Minor observability gain | XS |

---

## DevOps / Terraform polish (deferred)

| ID | Item | Why deferred | Effort |
|---|---|---|---|
| DEV-1 | `policies/aws.rego` `module_of()` fails on nested modules | Current usage is flat modules; fix before deeper compositions | XS |
| DEV-2 | Integration test coverage — add more runs for edge cases (`versioning_enabled=false`, explicit error expectations) | Started with 7 cases; expand as examples grow | M |
| DEV-3 | `docker-compose.yml` doesn't enforce `network_mode: none` despite offline claim | Compose v2 + bind-mounted volumes behave differently across platforms; needs testing per OS | S |
| DEV-4 | `entrypoint.sh` has dead code in case branch | Cosmetic | XS |
| DEV-5 | Multi-platform `docker buildx` build pipeline for amd64 + arm64 | Needs registry target; single-arch fine for internal use | M |
| DEV-6 | Auto-update `SUPPORTED` list in `moto-coverage-check.sh` from Moto release notes | Manual for now; Renovate-style bot later | M |
| DEV-7 | Pre-commit hooks (`tofu fmt`, `tflint`) | Optional — CI already enforces | S |

---

## Platform engineering (deferred)

| ID | Item | Why deferred | Effort |
|---|---|---|---|
| PLAT-1 | DORA / adoption telemetry (JSON log emission per stage) | Needs stakeholder decision on telemetry target (Datadog, Grafana, etc.) | M |
| PLAT-2 | Jenkinsfile feature parity with GHA (layer cache, artifacts, Slack notify) | Jenkins is second-tier for target orgs; fix when a Jenkins-heavy team adopts | M |
| PLAT-3 | Self-service override — `.tofu-test.override.yaml` for per-team Checkov skip lists, extra tflint configs | Needed when team #3+ joins | M |
| PLAT-4 | Exec-facing summary deck / one-pager derived from DETECTION.md | Ask: which stakeholder forum needs this | S |
| PLAT-5 | Renovate bot for tool version bumps (tofu, checkov, tflint, moto) | Requires platform-team ownership commitment | S |
| PLAT-6 | Scheduled "Moto coverage drift" report (weekly diff of new AWS services vs Moto support) | Valuable but needs a place to publish results | M |
| PLAT-7 | Image signing (cosign) + SBOM generation (syft) | Helpful for regulated orgs; overkill for pilot | M |

---

## Solutions-architecture (deferred)

| ID | Item | Why deferred | Effort |
|---|---|---|---|
| SA-1 | Multi-account / workspace reference architecture doc | Needs input from teams with real multi-account topologies | M |
| SA-2 | "Maturity matrix enforcement" — make L2 (dev-plan) mandatory in CI for prod-bound changes | Requires AWS credential story — out of scope for the offline POC | L |
| SA-3 | Maintenance ownership model: who owns upgrades, with what SLA? | Org decision | N/A |
| SA-4 | Evaluation of Moto Pro-tier (getmoto.org/pro) vs current OSS Moto | Needs eng-leadership discussion if OSS coverage gaps appear | S |
| SA-5 | Build-vs-buy revisit quarterly — is LocalStack still blocked? is there a new alternative? | Cadence decision | N/A |

---

## Known-blocked verification

- **Image rebuild with expanded module surface (2026-05-13)** — The scaffold
  was expanded from a single S3/IAM/DDB example to seven modules
  (vpc/iam/ec2/lambda/rds/cloudwatch/full-stack). The Dockerfile was updated
  to pre-cache the `archive` and `random` providers in addition to `aws`.
  Rebuild and full pipeline verification was blocked by a Docker Hub CDN
  outage returning 403 on `python:3.12-slim-bookworm` base image layers,
  compounded by a TLS cert issue against `registry.opentofu.org` from the
  same host. `tofu fmt -check -recursive` passes against all new modules.
  Next step: retry `make build` once upstream Docker Hub recovers, then
  run `make test` and re-baseline the snapshot via `make update-snapshot`.

## Nits

Batch-fixable in a single PR when someone has ~30 min:

- Add `reset` target to `.PHONY` in Makefile
- `.checkov.yaml` skip list grouped by service
- Check for newer `tflint-ruleset-aws` than 0.32.0 at each release cycle
- `docker-compose.yml` comment reconciliation with `network_mode`
- Warn (not fail) path for `moto-coverage-check.sh` — first-run visibility

---

## What we did NOT defer (and why it mattered)

For completeness, the items from the reviews that WERE addressed:

- **Offline guarantee** — wired `TF_CLI_CONFIG_FILE` + committed lock file
  (without these the "offline" claim was aspirational, not real).
- **Snapshot fidelity** — kept `tags_all`, stripped more volatile fields.
- **Image versioning** — `VERSION` + `scripts/build-tags.sh` + stable aliases.
- **Onboarding friction** — `CONTRIBUTING.md` + `new-module.sh` generator.
- **Adoption risk** — `policies/examples/` with 10 templates so team #2 isn't
  staring at a blank rego file.
- **False-sense-of-security** — DETECTION.md now has the "when the gate
  fails" section + L1/L2/L3 maturity matrix.
- **Supply-chain (partial)** — pinned all major tool versions in `VERSION`;
  GHA SHA-pinning deferred (SEC-1).
- **Moto coverage** — `moto-coverage-check.sh` as a first-class pipeline stage
  that fails when a new unsupported service appears.
