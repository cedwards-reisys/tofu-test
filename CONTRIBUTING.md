# Contributing a module to this pipeline

This doc covers: adding a new module, wiring it into tests, snapshotting, and
the conventions you need to follow for the PR gate to pass.

## 1. Scaffold

From inside the container (`make shell`):

```bash
new-module <name>
```

or from the host:

```bash
./scripts/new-module.sh <name>
```

This creates:

```
modules/<name>/
  main.tf
  variables.tf
  outputs.tf
tests/<name>/
  unit.tftest.hcl
  integration.tftest.hcl
```

The scaffolded module ships with the three required variables (`name`,
`environment`, `tags`) and the standard tag-merging pattern. **Do not** remove
these — conftest and checkov depend on them.

## 2. Define resources

Edit `modules/<name>/main.tf`. Keep to the conventions below so the policy
layer stays clean:

| Convention | Why |
|---|---|
| Use `local.required_tags` on every taggable resource | Conftest enforces `Name / Environment / ManagedBy` |
| Use `var.name` as the base name for every resource | Snapshot diffs stay readable |
| Avoid `count = 0` gating on public-facing resources | Checkov can't evaluate conditional resources well |
| Prefer separate `_versioning` / `_sse` / `_public_access_block` resources for S3 | Required by CIS S3 checks |

## 3. Wire into the root

Edit `main.tf`:

```hcl
module "<name>" {
  source      = "./modules/<name>"
  name        = "<unique-name>"
  environment = var.environment
  tags        = var.tags
}
```

Add corresponding outputs in `outputs.tf` if integration tests need them.

## 4. Write tests

**Unit tests** (`tests/<name>/unit.tftest.hcl`) — `command = plan`, no moto. Use for:
- Tag propagation assertions
- Variable validation (`expect_failures = [var.x]`)
- Conditional logic (feature flags, count, for_each shape)

**Integration tests** (`tests/<name>/integration.tftest.hcl`) — `command = apply` against moto. Use for:
- Output shape assertions
- ARN / name pattern checks
- Cross-resource references (role → bucket, role → table)

Keep each `run` block focused on one concern. The existing `modules/example/`
tests show good patterns.

## 5. Run locally

```bash
make test               # full pipeline
make unit               # unit tests only
make integration        # moto-backed tests only
make policy             # conftest + checkov-plan only
```

First run takes ~90s (image build). Subsequent runs: ~15-30s.

## 6. Baseline the snapshot

Once your module plans cleanly:

```bash
make update-snapshot
```

Commit `snapshots/plan.baseline.json`. Future PRs will diff against it — any
*unintended* plan change will fail the PR and force a conscious re-baseline.

## 7. Custom policies

If your module needs org-specific invariants beyond the built-in checkov rules:

- Write the policy as a `deny[msg]` rule in `policies/aws.rego`
- Add a test plan JSON fragment under `policies/tests/` and run `conftest verify`
  to keep policies self-tested

See `policies/examples/` for commented-out templates (region allowlist, tag
schema, allowed instance types, required VPC endpoints).

## Conventions summary

| File | Rule |
|---|---|
| `modules/<name>/` | One module per logical component |
| `tests/<name>/unit.tftest.hcl` | Plan-only, no moto |
| `tests/<name>/integration.tftest.hcl` | Apply against moto |
| Tags | Always merge `local.required_tags` |
| Naming | Lowercase, dash-separated, starts with `var.name` |
| Outputs | Every resource gets an output if integration tests need it |
| Snapshot | Commit `snapshots/plan.baseline.json`; update deliberately |

## When NOT to use this pipeline

- Testing IAM permission correctness → needs real AWS IAM simulator
- Testing service quotas / throttling → needs real AWS
- Testing Lambda execution behavior → needs real AWS or SAM local
- Testing cross-account/region effects → use dev AWS account

See [DETECTION.md](DETECTION.md) for the full detection surface.
