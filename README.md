# tofu-test

Offline, free, containerized OpenTofu testing. AWS API calls are served by
[moto](https://github.com/getmoto/moto) running inside the same container —
no LocalStack, no real AWS, **verified offline with `--network=none`**.

## Stack

| Layer | Tool | License |
|---|---|---|
| IaC engine | OpenTofu 1.8.5 | MPL 2.0 |
| AWS emulator | Moto 5.0.20 (standalone `moto_server`) | Apache 2.0 |
| Static lint | tflint 0.54 + AWS ruleset | MPL 2.0 |
| Security / compliance scan | Checkov 3.2.334 (~750 AWS rules) | Apache 2.0 |
| Custom policy | conftest 0.56 + OPA (rego) | Apache 2.0 |
| Native tests | `tofu test` (`.tftest.hcl`) | MPL 2.0 |

Tool versions are tracked in [`VERSION`](VERSION) and baked into the image tag.

## Docs

| Doc | Purpose |
|---|---|
| [DETECTION.md](DETECTION.md) | What issues get caught, detection % by category, L1/L2/L3 maturity matrix, "when the gate fails" runbook |
| [CONTRIBUTING.md](CONTRIBUTING.md) | How to add a new module and wire tests (plus `new-module.sh` generator) |
| [FUTURE-WORK.md](FUTURE-WORK.md) | Deferred hardening items from four domain reviews (security, devops, platform, architecture) |

## Example stack

The bundled modules demonstrate a representative multi-service deployment:

| Module | Resources |
|---|---|
| `modules/vpc` | VPC, public/private subnets, IGW, NAT, route tables, flow logs + IAM |
| `modules/iam` | Role, inline policies, managed policy attachments, optional instance profile |
| `modules/ec2` | Launch template (IMDSv2 + encrypted EBS), security group (ingress/egress rules), instances |
| `modules/lambda` | Function (runtime allowlist, tracing), IAM role (scoped logs), log group, archive zip |
| `modules/rds` | DB instance (encryption, backups), subnet group, parameter group, security group, random password |
| `modules/cloudwatch` | SNS topic (KMS), log groups, metric alarms, optional dashboard |
| `modules/full-stack` | Composite wiring all six together — realistic three-tier-ish deployment |

The root (`main.tf`) instantiates `modules/full-stack`, so `tofu plan` exercises
the full end-to-end surface.

## How it stays offline

Build phase pulls GitHub releases and pip packages. **Runtime phase makes zero
outbound connections.** Verified by running the full pipeline with Docker's
`--network=none`.

- Providers installed via `provider_installation { filesystem_mirror { ... } }`
  pointing at `/opt/tofu/providers` (aws + archive + random all pre-cached)
- tflint AWS ruleset pre-cached in `/opt/tflint/plugins`
- Checkov telemetry silenced via `BC_SKIP_MAPPING=true` + `--skip-download`
- Moto readiness probe uses bash `/dev/tcp` — no DNS
- `reset-moto` uses python stdlib — no curl needed

## Quick start

```bash
make build              # one-time; pulls and caches everything into the image
make test               # build + full pipeline
make test-fast          # pipeline only, assumes image exists
make shell              # interactive container
```

Individual stages (all require a prior `make build`):

```bash
make lint               # tflint only
make checkov            # checkov HCL + plan
make unit               # tofu test plan-only (all tests/<module>/unit.tftest.hcl)
make policy             # conftest + checkov-plan + moto-coverage
make integration        # apply against moto (all tests/<module>/integration.tftest.hcl)
make snapshot           # plan diff against baseline
make update-snapshot    # accept current plan as new baseline
make new-module NAME=my-service
make clean              # remove local .terraform/ and temp artifacts
```

## Pipeline stages

1. `tofu fmt -check`
2. `tflint` (AWS ruleset, fails on plugin download issues)
3. `tofu init` (providers served from the in-image `filesystem_mirror`)
4. `tofu validate`
5. **Checkov (HCL)** — ~750 AWS security/compliance rules against raw HCL
6. `moto_server` starts on `localhost:5000`
7. **Unit tests** — `tofu test` with `command = plan`, auto-discovered across `tests/**/unit.tftest.hcl`
8. **Checkov (plan)** — same rules, applied to resolved plan JSON
9. **Policy tests** — `conftest` against org-specific rego rules
10. **Moto coverage check** — warns if the plan references a service not in
    the known-supported Moto list
11. **Integration tests** — `tofu test` with `command = apply`, hitting moto
    (auto-discovered across `tests/**/integration.tftest.hcl`)
12. **Plan snapshot** — normalized plan diffed against `snapshots/plan.baseline.json`
13. **Infracost** (opt-in, `SKIP_COST=0` + `INFRACOST_API_KEY`)

Stages are independently skippable via `SKIP_*=1` env vars. See
`scripts/run-tests.sh` for the full list.

## Test layout

```
tests/
├── vpc/         unit.tftest.hcl   integration.tftest.hcl
├── iam/         unit.tftest.hcl   integration.tftest.hcl
├── ec2/         unit.tftest.hcl   integration.tftest.hcl
├── lambda/      unit.tftest.hcl   integration.tftest.hcl
├── rds/         unit.tftest.hcl   integration.tftest.hcl
├── cloudwatch/  unit.tftest.hcl   integration.tftest.hcl
└── full-stack/  unit.tftest.hcl   integration.tftest.hcl
```

Each `unit.tftest.hcl` uses `module { source = "./modules/<name>" }` per run,
so tests target their module in isolation (no root plumbing needed). Integration
tests that require a VPC stand one up via a chained `run` block.

## Image tagging

Build produces three tags:

```
tofu-test:local                                          # convenience
tofu-test:stable-s1                                      # schema-pinned alias
tofu-test:tofu1.8.5-checkov3.2.334-tflint0.54.0-s1       # full matrix
```

Teams should pin to the matrix tag in CI for reproducibility. The schema suffix
(`-s1`) bumps when the image's contract (env vars, cache layout, scripts)
changes in an incompatible way.

Update versions by editing `VERSION` and re-running `make build`.

## CI integration

- `.github/workflows/pr-check.yml` — GitHub Actions: parallel stages, cached
  image build, Checkov SARIF upload to code-scanning, PR comment with snapshot
  diff summary
- `ci/Jenkinsfile` — equivalent declarative Jenkins pipeline (feature parity
  work tracked in FUTURE-WORK.md)

## Files

```
Dockerfile                     # multi-stage image build
docker-compose.yml             # convenience runner
Makefile                       # dev loop shortcuts
VERSION                        # tool version matrix
.checkov.yaml                  # checkov skip config (justify every skip)
.tflint.hcl                    # tflint AWS ruleset config
main.tf / variables.tf / ...   # root config, provider wired to moto
modules/
  vpc/ iam/ ec2/ lambda/ rds/ cloudwatch/  # standalone service modules
  full-stack/                              # composite wiring the above
tests/<module>/*.tftest.hcl    # per-module unit + integration tests
policies/aws.rego              # enforced org policies
policies/examples/             # 10 commented-out policy templates
scripts/                       # pipeline orchestration + helpers
snapshots/                     # regression baselines (committed)
.github/workflows/pr-check.yml # GHA PR gate
ci/Jenkinsfile                 # Jenkins PR gate
```

## Notes on Moto

- Runs entirely in-process — no network egress after install
- Coverage for core services (S3, IAM, DynamoDB, EC2, KMS, SNS, SQS, Lambda,
  CloudFormation, RDS, CloudWatch, ...) is high; less common services may need
  specific fixtures
- `reset-moto` wipes state instantly so tests start clean
- Not a drop-in substitute for real AWS — subtle behaviors (eventual consistency,
  IAM policy evaluation, service quotas) are approximated or absent
- `scripts/moto-coverage-check.sh` warns when the plan references a service not
  in the known-supported list — catches the "new service in module, Moto has
  no backend" failure mode early

See [DETECTION.md](DETECTION.md) for the full breakdown of what's caught vs not.

## Air-gapped installation

The Docker build is the only phase that needs internet. To deploy into an
air-gapped environment:

1. Build on a connected host: `make build`
2. Save the image: `docker save tofu-test:stable-s1 | gzip > tofu-test.tar.gz`
3. Transfer the tarball to the air-gapped host and `docker load`
4. Run with `--network=none` to verify no outbound connections are attempted

The image contains OpenTofu, the AWS / archive / random provider plugins,
tflint + its AWS ruleset, conftest, checkov, and moto — no further downloads
required.

## Adding a new module

```bash
make new-module NAME=my-service
```

Scaffolds `modules/my-service/` + `tests/my-service/` with the required
variable contract and starter test files. See
[CONTRIBUTING.md](CONTRIBUTING.md).
