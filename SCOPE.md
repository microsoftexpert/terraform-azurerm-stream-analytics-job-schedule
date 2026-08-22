# SCOPE — terraform-azurerm-stream-analytics-job-schedule

## Design intent

Controls the **run state** of an existing Stream Analytics job, as the keystone
`azurerm_stream_analytics_job_schedule` named `this`. The module exists to make one fact impossible to miss:
**this resource creates nothing.** Its create calls the job's START operation and its delete calls STOP, so
`terraform apply` starts a job and `terraform destroy` stops one — and a running job bills for its streaming
units whether or not any events arrive. Everything else in the module follows from that: the ID is
synthesised and is not an ARM Resource ID, there is no import guard at all, and the two cross-field rules
the provider defers to apply are treated differently because one is configuration and one is runtime state.

## In scope

- `azurerm_stream_analytics_job_schedule` — keystone `this` (single, and at most one per job).

## Out of scope / consumed by id

- The **Stream Analytics job** itself, consumed by Resource ID, owned by
  `terraform-azurerm-stream-analytics-job`. This module starts and stops it; it does not create or configure
  it.
- 🔴 The job's **inputs, outputs and transformation query**, all owned by sibling modules. They must exist
  and be valid *before* a start can succeed — a job whose query names a missing input fails in the service,
  not in Terraform.
- The **job's working storage account**, owned by
  `terraform-azurerm-stream-analytics-job-storage-account` — the other virtual record on the same job.
- 🔴 The **decision to be running at all**. This module makes run state a Terraform-managed property, which
  means a `destroy` — including an accidental one, or a targeted replace — stops a production pipeline.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `stream_analytics_job_id` | `string` | `terraform-azurerm-stream-analytics-job` output `id` |

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Microsoft.StreamAnalytics/streamingJobs/start/action`** and
  **`Microsoft.StreamAnalytics/streamingJobs/stop/action`** on the target job. These are the two operations
  this resource actually performs.
- **`Microsoft.StreamAnalytics/streamingJobs/read`** on the job, which the provider needs to inspect the
  last-output time and to refresh.

> 🔴 **These permissions start and stop a production pipeline.** They are not configuration rights. Anyone
> who can apply this module can halt data processing, and anyone who can destroy it will. Treat them as
> operational rather than as part of a general Contributor grant.

## Azure Prerequisites

- An existing **Stream Analytics job**, whose Resource ID is passed here.
- The job's **inputs, outputs and transformation query already configured and valid** — a start against an
  incomplete job fails in the service.
- For `start_mode = "LastOutputEventTime"`: the job must have **produced output on a previous run**. On a
  job that has never run, that mode always fails the first apply.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Terraform's synthesised ID — **not an ARM Resource ID** | review only |
| `stream_analytics_job_id` | The job's REAL Resource ID | **RBAC scoping** |
| `stream_analytics_job_name` | Parsed from the job ID | sibling modules |
| `resource_group_name` | Parsed from the job ID | sibling modules |
| `start_mode` | Where the job begins reading | review |
| `start_time_configured` | What configuration supplied, or null | **design review** |
| `start_time_effective` | What Azure returned | **design review** |
| `start_time_was_left_to_the_service` | True when the argument was omitted | design review |
| `last_output_time` | When the job last produced output | **operational review** |
| `start_time_supplied_but_unused` | A timestamp with a mode that ignores it | design review |
| `depends_on_a_previous_run` | True for `LastOutputEventTime` | **operational review** |
| `applying_this_starts_the_job_and_destroying_it_stops_the_job` | Constant true | **change planning** |
| `a_running_job_bills_whether_or_not_events_arrive` | Constant true | **cost review** |
| `the_id_is_synthesised_and_is_not_an_arm_resource_id` | Constant true | **composition review** |
| `there_is_no_import_guard_on_this_resource` | Constant true | import review |
| `the_custom_time_pairing_is_enforced_here_and_the_previous_run_rule_cannot_be` | Constant true | design rationale |
| `the_provider_validates_a_broader_date_grammar_than_it_parses` | Constant true | design rationale |
| `nothing_here_creates_or_configures_the_job` | Constant true | operational review |
| `stopping_the_job_outside_terraform_is_invisible` | Constant true | **drift review** |
| `all_four_timeouts_are_honoured_here` | Constant true | design rationale |
| `force_new_fields` | The job ID alone | **change planning** |
| `fields_azure_returns_on_read` | Where drift is detectable | drift review |
| `this_resource_supports_no_azure_resource_tags` | Constant true | tagging policy |

## Provider gotchas

- 🔴 **Create STARTS the job; delete STOPS it.** The create function calls the streaming job's start
  operation and polls to completion; the delete calls stop. Nothing is created or deleted.
- 🔴 **A running job bills for its streaming units regardless of throughput.** An idle running job is a
  full-price running job, and this resource is what puts it in that state.
- 🔴 **The ID is synthesised with a hardcoded `schedule/default` segment** — the provider's own source calls
  the resource virtual and the segment hardcoded. It is **not** an RBAC scope or a lock target.
- 🔴 **There is no import guard**, the rarest of the five shapes in this provider. The create reads the job
  only to inspect its last-output time; applying against an already-started job issues another start.
- 🔴 **`start_time` is Optional AND Computed.** Omitting it preserves whatever Azure holds rather than
  clearing it, so the configured and effective values can differ — both are emitted.
- 🔴 **The provider validates ISO8601 and parses RFC3339, discarding the parse error.** A legal ISO8601 value
  that is not RFC3339 is accepted and sent as the **zero time**. This module refuses those forms.
- ⚠️ **`start_mode = "LastOutputEventTime"` requires a previous run** — a runtime-state precondition no
  configuration can express, enforced by the provider at apply.
- ⚠️ **The `LastOutputEventTime` path dereferences the job lookup without a nil check** on a route reachable
  when the job does not exist, so that combination fails inside the provider rather than with a clean error.
- ✅ **All four `timeouts` fields are honoured**, and here they bound a real job start and stop.
- The provider will not initialize without a caller-side `features {}` block.

## Design decisions

- Per this module suite's standalone-module convention, the single keystone resource is named `this` — though
  what it keystones is a run state rather than a record, which the module says plainly rather than letting
  the convention imply otherwise.
- 🔴 **The start/stop behaviour and its billing consequence are emitted as two separate constant outputs**,
  not one. The first is what the resource does; the second is what it costs. A reader scanning for cost
  exposure should not have to infer it from a sentence about lifecycle functions.
- 🔴 **The `id` output carries a warning in its own description rather than being suppressed.** It is
  genuinely Terraform's ID and a caller may need it — but it is not an ARM Resource ID, and emitting it
  without saying so would invite its use as an RBAC scope. The job's real ID is emitted beside it.
- **The two cross-field rules are treated differently on principle.** `CustomTime` requires `start_time` — a
  statement about the configuration, so it is mirrored at plan and the failure arrives early.
  `LastOutputEventTime` requires a previous run — a statement about the running service, which no
  configuration can express — so it is reported through `depends_on_a_previous_run` and left to apply. The
  pairing is **placed** on `start_time`, because a validation condition must reference its own variable.
- 🔴 **The module is deliberately STRICTER than the provider on `start_time`.** The house rule is normally to
  enforce only what the provider enforces — but here the provider accepts values it then silently discards,
  producing state and reality that disagree with no signal at all. That is the case where this suite refuses
  rather than reports, and the error message says exactly why the module is stricter.
- **The inverse of the `CustomTime` pairing is NOT enforced.** A `start_time` supplied alongside a mode that
  ignores it is accepted by the provider, so refusing it would reject a working configuration — and a
  `validation {}` failure blocks `terraform destroy` as well as apply. It is reported instead.
- **`start_time_configured` and `start_time_effective` are emitted separately** because the field is
  Optional and Computed: a null configuration value does not mean the job has no start time.
- All argument, default, force-new, timeout and validation facts are confirmed against the live provider
  schema and the provider source at the pinned 4.x line — including reading the create, read *and* delete
  functions, which is how the start/stop behaviour, the synthesised ID and the absent import guard were
  found. The ISO8601/RFC3339 divergence was established by testing both grammars against the same values.
