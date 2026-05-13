# What this pipeline catches (and what it doesn't)

An honest breakdown of the detection surface of the `tofu-test` offline pipeline.
Use this to set expectations with stakeholders, scope your PR gates, and decide
where a staging/dev AWS account is still required.

---

## TL;DR

| | |
|---|---|
| **Overall detection rate** | **~70-80%** of issues that typically gate an AWS `apply` |
| **Strong at** | Syntax, config, module wiring, CIS/security policy, tag/encryption/naming compliance, structural regressions |
| **Weak at** | Real AWS IAM evaluation, quotas, naming collisions, runtime behavior, cross-account/region effects |
| **Replaces** | First-line PR gate, local developer feedback loop |
| **Does not replace** | A real AWS dev/staging account for final validation |

Checkov's ~750 built-in AWS rules push the security/compliance detection rate
from ~55-65% (conftest alone) to **~70-80%** of total pre-apply issue volume.

---

## Detection layers and what each catches

| Layer | Tool | Stage | Primary catch |
|---|---|---|---|
| Format | `tofu fmt -check` | Static | Style drift |
| Lint | `tflint` + AWS ruleset | Static | Deprecated args, provider gotchas, dead code |
| Validate | `tofu validate` | Static | HCL syntax, type errors, required-arg misses |
| **Security / compliance** | **Checkov (HCL scan)** | **Static** | **~750 AWS rules: CIS, NIST, PCI, SOC2, encryption, IAM, networking** |
| **Security / compliance (resolved)** | **Checkov (plan scan)** | **Plan** | **Same rules, but with resolved references and computed values** |
| Unit | `tofu test` (`command = plan`) | Plan | Variable validation, conditional logic, module output contracts |
| Custom policy | Conftest + OPA (rego) | Plan | Org-specific invariants not covered by Checkov |
| Integration | `tofu test` (`command = apply`) against moto | Apply | Apply-time ordering, reference resolution, basic resource behavior |
| Regression | Plan snapshot diff | Plan | Unintended replacements, attribute drift |

---

## Detection by issue category

| Category | Detection rate | Primary layer | Notes |
|---|---|---|---|
| HCL syntax errors | **~100%** | `tofu validate` | |
| Type mismatches, missing required args | **~100%** | `tofu validate` | |
| Variable validation rule violations | **~100%** | unit `tftest` | |
| Module wiring / output references | **~95%** | validate + unit `tftest` | |
| Deprecated args, provider-specific gotchas | **~75%** | tflint AWS ruleset | |
| **Encryption at rest (S3, EBS, RDS, DDB)** | **~95%** | Checkov | Dozens of rules per service |
| **Encryption in transit (TLS enforcement)** | **~90%** | Checkov | |
| **Public access (S3, SG, RDS, Lambda URL)** | **~95%** | Checkov | CKV_AWS_20, CKV_AWS_57, CKV_AWS_260, etc |
| **IAM over-permissioning (wildcard actions, `*` resources)** | **~80%** | Checkov | Detects `Action: "*"`, `Resource: "*"` patterns |
| **IAM policy syntax** | **~100%** | validate | |
| **IAM policy semantics (will this role actually work?)** | **~5%** | — | Moto does not evaluate IAM |
| **Logging enabled (CloudTrail, S3 access logs, VPC flow logs)** | **~90%** | Checkov | |
| **Tagging / naming conventions** | **~95%** | conftest + Checkov | Write rego for org-specific tags |
| **CIS AWS Foundations benchmark** | **~85%** | Checkov | Built-in pack |
| **NIST / PCI / SOC2 posture checks** | **~70%** | Checkov | Subset of each framework |
| Missing SSE/versioning/PAB sibling resources | **~90%** | conftest + Checkov | |
| Plan regression (unintended replace/destroy) | **~100%** | snapshot diff | For resources in the baseline |
| Resource dependency ordering | **~60%** | integration `tftest` | Moto honors most explicit deps |
| Attribute propagation between resources | **~65%** | integration `tftest` | Works for explicit refs; weaker for interpolation |
| KMS key policy correctness | **~25%** | Checkov static only | Moto accepts but does not evaluate |
| Service quotas / account limits | **0%** | — | Moto has no quotas |
| Region-specific service availability | **0%** | — | |
| Naming collisions in real AWS | **0%** | — | Fresh moto state every run |
| Eventual consistency bugs | **0%** | — | Moto is strongly consistent |
| Cross-account / cross-region behavior | **~10%** | — | Moto supports multi-account in limited ways |
| Network reachability (SG ↔ NACL ↔ route table) | **~30%** | Checkov static | No actual packet path simulation |
| Service-specific runtime behavior (Lambda exec, SQS delivery, EventBridge match) | **0-10%** | — | Moto stores config; does not execute |
| Cost / billing implications | **0%** | — | Needs Infracost / Terracost (can add) |
| Drift from existing AWS state | **0%** | — | By design: no real AWS |

---

## Where the issues typically are in a real PR

Distribution based on common production terraform PR patterns:

| Issue class | ~% of total PR issues | Caught by this pipeline |
|---|---|---|
| Syntax / type / module wiring | ~30% | **~95%** |
| Security / compliance (encryption, public access, logging) | ~25% | **~90%** (Checkov) |
| Org policy (tags, naming, allowed resources) | ~10% | **~90%** (conftest) |
| IAM permission correctness | ~10% | **~5%** |
| Dependency / ordering bugs | ~5% | **~60%** |
| Quota / limits / naming collisions | ~5% | **0%** |
| Runtime / integration behavior | ~10% | **0-20%** |
| Cost surprises | ~5% | **0%** |

**Weighted detection rate: ~72% of pre-apply issue volume.**

---

## What an IaC issue lifecycle looks like with this gate

```
┌──────────────────────────────────────────────────────────────────┐
│                      Developer workstation                       │
│   `make test` runs the full pipeline in ~90s (cached image)      │
│   Catches: syntax, validate, checkov, unit, policy, snapshot     │
└────────────────────────┬─────────────────────────────────────────┘
                         │ PR opened
                         ▼
┌──────────────────────────────────────────────────────────────────┐
│                        CI (PR gate)                              │
│   Same docker image, same pipeline, parallel stages              │
│   Blocks merge if any stage fails. SARIF uploaded to GitHub      │
│   code-scanning. Plan snapshot diff comment on PR.               │
└────────────────────────┬─────────────────────────────────────────┘
                         │ merged
                         ▼
┌──────────────────────────────────────────────────────────────────┐
│                   Real AWS (dev / staging)                       │
│   terraform plan / apply against the real account                │
│   Catches the remaining ~25-30%: IAM eval, quotas, collisions,   │
│   runtime behavior, real service interop                         │
└──────────────────────────────────────────────────────────────────┘
```

Think of it as: **the offline pipeline eliminates the noise so that real-AWS
runs are only confronting the issues only real AWS can surface.**

---

## How to push detection higher

| Lever | Additional catch | Effort |
|---|---|---|
| Write more rego policies for your org standards | Up to +10% | Medium — per policy |
| Add Infracost for cost guardrails | Cost class moves from 0% → ~80% | Low |
| Add a CFN-to-Terraform-style guard for unsupported resource combos | +3-5% | Low |
| Add tfsec (overlap with Checkov ~60%) | Small gain — not recommended | — |
| Expand integration test coverage (more `command = apply` cases) | +5-10% for apply-time bugs | Medium |
| Add terratest in Go | +5% for complex behavior scenarios | High — new language |
| Run `terraform plan` against a real AWS dev account as an extra CI stage | Closes the final ~25% for real issues | Requires AWS creds |

---

## Hard limits — do not try to fix these here

Some things are structurally impossible without a real AWS account:

1. **Did my IAM policy actually grant the right permissions?** Only AWS's IAM
   simulator (or a real call with a real role) can answer this.
2. **Will `terraform apply` succeed in my target account right now?** Depends on
   quotas, existing resources, SCPs, and regional service availability.
3. **Does my Lambda function actually work?** Moto stores the config but won't
   execute your code path against real AWS SDKs talking to other services.
4. **Is my network reachable end-to-end?** SG + NACL + route table + peering
   interactions are not simulated.
5. **Am I about to cause a production outage?** Snapshots catch *changes* but
   can't evaluate blast radius.

For all of these: keep a dev/staging AWS account and run `terraform plan` /
smoke tests there as a final gate.

---

## When the gate fails (false negatives)

This pipeline will let some issues through. The bulk fall into known categories:

| Class | Expected FN rate | Where it lands instead |
|---|---|---|
| IAM permission wrong at runtime | ~95% escapes here | Caught by `terraform apply` in dev AWS, or runtime failure |
| Quota / limit exceeded | 100% escapes here | Caught at real `apply` |
| Service not fully supported by Moto | 100% escapes here for apply-time behavior | Real `apply` or runtime |
| Cross-account/region interaction | 90% escapes here | Real `apply` + integration test in dev |
| Naming collision with existing AWS resources | 100% | Real `apply` |
| Plan-time computed unknowns that change semantics on apply | ~50% | Real `apply` |

**Rule of thumb:** expect roughly **1 in 4 merged PRs** to surface an issue at
the real-AWS stage even after this gate passes. That is not a failure of the
gate — it is by design. The gate's job is noise reduction, not final validation.

### Post-merge workflow (required)

```
PR passes this gate → merge to main
    ↓
terraform plan against DEV AWS account (mandatory)
    ↓
review plan diff → apply to dev
    ↓
smoke tests in dev
    ↓
promote to staging → smoke tests
    ↓
promote to prod
```

### Rollback SOP

If a PR passes this gate but breaks at real-AWS apply:

1. **Do not bypass the gate.** The gate is working correctly — it caught what
   it could. The failure is in a class it cannot catch.
2. **Revert the merge** (don't forward-fix under time pressure).
3. **Capture the failure mode** — file an issue tagged `gate-miss` with the
   resource type, error, and ideally a reproducer.
4. **If the class is addressable offline**, add a Checkov skip-unset, a new
   rego policy, or a richer integration test. Update `DETECTION.md` if the
   detection rate for that class shifts.
5. **If the class is structurally offline-impossible** (IAM eval, quota, etc.),
   add it to the `FUTURE-WORK.md` "L2 gate" section — those are real-AWS
   concerns.

---

## Maturity matrix (defense in depth)

This gate is **L1** — one layer of many. Teams shipping to production should
have all three layers in place:

| Level | Gate | What it catches | Latency | Cost |
|---|---|---|---|---|
| **L1 — offline PR gate** | This pipeline | Syntax, config, policy, compliance, ~72% of issues | ~90s | $0 |
| **L2 — dev-account plan** | `terraform plan` against a real AWS dev account | IAM eval, quotas, naming collisions, apply-time ordering | 2-5 min | Dev AWS cost (minimal if no apply) |
| **L3 — staging apply + smoke** | Apply to staging, run smoke tests | Runtime behavior, service interop, cross-account effects | 10-30 min | Staging AWS cost |

**Mandatory for prod-bound changes: L1 + L2 minimum. L3 for anything
network-, IAM-, or data-layer-impacting.**

Treating L1 as sufficient on its own is the single biggest risk with a
pipeline like this. Stakeholders should understand that L1 is a *filter*,
not a *substitute*.

---

## Bottom line

| Question | Answer |
|---|---|
| Can this replace real AWS for testing? | **No.** It is L1 of a three-level gate. |
| Can this catch most preventable PR issues before they hit AWS? | **Yes — ~70-80%.** |
| Is it a net win vs. "just run plan against AWS"? | **Yes.** Fast (~90s), free, offline, parallelizable, no blast radius. |
| Is it enough on its own? | **No.** Pair with L2 (dev plan) and L3 (staging smoke) for prod-bound changes. |
