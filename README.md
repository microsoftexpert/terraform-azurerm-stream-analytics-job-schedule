# ☁️ Azure **Stream Analytics Job Schedule** Terraform Module

> The run state of a Stream Analytics job — `apply` starts it, `destroy` stops it — targeting
> `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![Resources](https://img.shields.io/badge/resources-1-2E7D32)](#)
[![Risk](https://img.shields.io/badge/risk-destroy%20STOPS%20the%20job-B45309)](#)

---

## 🧩 Overview

- ▶️ Controls whether an existing Stream Analytics job is **running**, and where in the stream it begins
  reading when it starts.
- 🔴 **This resource creates nothing.** Its create calls the job's START operation and its delete calls
  STOP — so `terraform apply` starts a job and `terraform destroy` stops one.
- 💸 Records the consequence that reaches a bill: **a running job charges for its streaming units whether or
  not any events arrive.**
- 🪪 Records that the **`id` is synthesised and is not an ARM Resource ID** — the provider appends a
  hardcoded `schedule/default` to the job's ID because no such ARM resource exists.
- 🧪 Enforces the one cross-field rule that is *configuration* (`CustomTime` needs `start_time`) and reports
  the one that is *runtime state* (`LastOutputEventTime` needs a previous run).
- ⏱️ Is **stricter than the provider** on `start_time`, because the provider validates a broader date
  grammar than it parses and discards the parse error.
- 🏷️ Carries no `tags` and no `location`; the universal tail is `timeouts` only.

> 💡 **Why it matters:** the name says "schedule", which sounds like configuration. It is not — it is a
> switch. A plan that shows this resource being destroyed is a plan to halt a production pipeline, and
> nothing in the plan output says so. That is the whole reason this module exists as a documented thing
> rather than a one-line resource block.

---

## ❤️ Support this project

If this module saved you time:

- ⭐ **Star the repository** — it helps other people find it.
- 💼 **Connect on LinkedIn** — [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee** — [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
  RG["terraform-azurerm-resource-group"]
  JOB["terraform-azurerm-stream-analytics-job"]
  THIS["terraform-azurerm-stream-analytics-job-schedule"]
  SJA["terraform-azurerm-stream-analytics-job-storage-account"]
  IN["the job's inputs and outputs, which must exist before a start succeeds"]
  RUN["the RUNNING job, which bills for its streaming units"]

  RG -->|"name and location"| JOB
  JOB -->|"id, a single Resource ID"| THIS
  JOB -->|"id, a single Resource ID"| SJA
  SJA -.->|"a sibling that patches the job instead of starting it"| THIS
  IN -.->|"must be configured first, or the start fails in the service"| THIS
  THIS -->|"apply STARTS it, destroy STOPS it"| RUN

  classDef me fill:#0078D4,stroke:#004578,stroke-width:2px,color:#ffffff
  classDef target fill:#004578,stroke:#00243d,stroke-width:2px,color:#ffffff
  classDef sib fill:#eef3f8,stroke:#9db4c9,color:#1a2733

  class THIS me
  class JOB target
  class RG,SJA,IN,RUN sib
```

The dotted edges carry the design advice. The job's **inputs, outputs and query** must all be configured and
valid before a start can succeed — a start against an incomplete job fails in the service, not in Terraform.
The **job storage account** is the other virtual record on the same job: it patches a property where this one
changes run state.

---

## 🧬 What this module builds

```mermaid
flowchart TB
  JOBID["stream_analytics_job_id, the whole identity"]
  MODE["start_mode: CustomTime, JobStartTime or LastOutputEventTime"]
  TIME["start_time, RFC3339, required only for CustomTime"]
  THIS["azurerm_stream_analytics_job_schedule.this"]
  OID["id, synthesised, NOT an ARM Resource ID"]
  OSTART["applying_this_starts_the_job_and_destroying_it_stops_the_job"]
  OBILL["a_running_job_bills_whether_or_not_events_arrive"]
  OPREV["depends_on_a_previous_run"]

  JOBID --> THIS
  MODE --> THIS
  TIME --> THIS
  THIS --> OID
  THIS --> OSTART
  THIS --> OBILL
  THIS --> OPREV

  classDef me fill:#0078D4,stroke:#004578,stroke-width:2px,color:#ffffff
  classDef target fill:#004578,stroke:#00243d,stroke-width:2px,color:#ffffff
  classDef sib fill:#eef3f8,stroke:#9db4c9,color:#1a2733

  class THIS me
  class OID target
  class JOBID,MODE,TIME,OSTART,OBILL,OPREV sib
```

**Resource inventory**

| Resource | Count | Notes |
|---|---|---|
| `azurerm_stream_analytics_job_schedule` | 1 (`this`) | at most one per job; creates nothing |

```
/subscriptions/SUB/resourceGroups/RG/providers/Microsoft.StreamAnalytics/streamingJobs/JOB/schedule/default
```

> 🔴 That is **not** an ARM Resource ID. The provider synthesises it by appending a hardcoded
> `schedule/default` to the job's own ID. Use `stream_analytics_job_id` wherever a real ID is wanted.

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module** — the caller configures the provider, its authentication, and the mandatory `features {}` block |
| Resources created | **0** — this resource starts and stops an existing job |

**Schema notes that bite**

- 🔴 **Create STARTS the job; delete STOPS it.** The create function calls the streaming job's start
  operation and polls to completion; the delete calls stop. Nothing is created and nothing is deleted.
- 💸 **A running job bills for its provisioned streaming units regardless of throughput.** An idle running
  job is a full-price running job, and this resource is what puts it in that state.
- 🔴 **The `id` is synthesised and is not an ARM Resource ID.** The provider's own source calls the resource
  virtual and the last segment hardcoded. It is not an RBAC scope and not a management-lock target.
- 🔴 **There is no import guard** — the rarest of the five shapes in this provider. The create reads the job
  only to inspect its last-output time, so applying against an already-started job issues another start.
- 🔴 **`start_time` is Optional AND Computed.** Omitting it preserves whatever Azure holds rather than
  clearing it, so the configured and effective values can differ — this module emits both.
- 🔴 **The provider validates ISO8601 and parses RFC3339, discarding the parse error.** A value such as
  `"2024-01-01T00:00:00"` (no offset), `"2024-01-01T00:00:00+0100"` (basic-format offset),
  `"20240101T000000Z"` or `"2024-01-01"` passes the provider's check, fails the parse silently, and is sent
  as the **zero time**. This module refuses those forms.
- ⚠️ **`start_mode = "LastOutputEventTime"` requires the job to have produced output before** — a runtime
  precondition no configuration can express, enforced by the provider at apply. On a job that has never run
  it always fails the first apply.
- ⚠️ **That same path dereferences the job lookup without a nil check** on a route reachable when the job
  does not exist, so the combination fails inside the provider rather than with a clean message.
- ✅ **All four `timeouts` fields are honoured**, and here they bound a real job start and stop rather than a
  record write.
- **Force-new:** `stream_analytics_job_id` alone. Note what replacement *means* here — a stop followed by a
  start, not a rewrite.

---

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Microsoft.StreamAnalytics/streamingJobs/start/action`** and **`.../stop/action`** on the target job —
  the two operations this resource actually performs.
- **`Microsoft.StreamAnalytics/streamingJobs/read`** on the job, for the last-output-time lookup and the
  refresh.

> 🔴 **These are operational permissions, not configuration ones.** Anyone who can apply this module can halt
> data processing, and anyone who can destroy it will. Grant them deliberately rather than as part of a
> blanket Contributor role.

---

## Azure Prerequisites

- An existing **Stream Analytics job**, whose Resource ID is passed here.
- The job's **inputs, outputs and transformation query already configured and valid** — a start against an
  incomplete job fails in the service.
- For `start_mode = "LastOutputEventTime"`: the job must have **produced output on a previous run**.
- The caller configures `provider "azurerm" { features {} }`, authentication, and the subscription.

---

## 📁 Module Structure

```
terraform-azurerm-stream-analytics-job-schedule/
├── providers.tf     # required_version, pinned azurerm ~> 4.0, no provider block
├── variables.tf     # 4 typed inputs, 5 validations, the universal timeouts tail
├── main.tf          # the keystone `this`, dynamic timeouts
├── outputs.tf       # 23 outputs: id first, then run-state, cost and behaviour flags
├── README.md        # this file
├── SCOPE.md         # the cross-module contract
├── LICENSE          # MIT
└── .gitignore
```

---

## ⚙️ Quick Start

```hcl
module "telemetry_running" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "JobStartTime"
}
```

> 🔴 **That apply starts the job.** `applying_this_starts_the_job_and_destroying_it_stops_the_job` is `true`,
> and `a_running_job_bills_whether_or_not_events_arrive` is `true`. There is no `name`: a job has at most one
> schedule.

> ⚠️ The caller configures the provider, including the mandatory `features {}` block.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source |
|---|---|---|
| `stream_analytics_job_id` | `string` | `terraform-azurerm-stream-analytics-job` → `id` |

**Emits**

| Output | Description |
|---|---|
| `id` | Terraform's synthesised ID — **not** an ARM Resource ID |
| `stream_analytics_job_id` | The job's real Resource ID, for RBAC scoping |
| `start_mode` | Where the job begins reading |
| `last_output_time` | When the job last produced output |
| `applying_this_starts_the_job_and_destroying_it_stops_the_job` | Constant `true` |
| `a_running_job_bills_whether_or_not_events_arrive` | Constant `true` |

---

## 📚 Example Library

<details><summary><strong>1 · Start at the moment the job starts</strong></summary>

```hcl
module "telemetry_running" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "JobStartTime"
}
```

> 💡 The simplest mode and the usual one for a new pipeline: events that arrived before the start are not
> processed. No `start_time` is needed or read.

</details>

<details><summary><strong>2 · Backfill from a known instant</strong></summary>

```hcl
module "telemetry_backfill" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "CustomTime"
  start_time              = "2024-01-01T00:00:00Z"
}
```

> ⚠️ **`CustomTime` requires `start_time`.** The provider enforces that at *apply*; this module rejects the
> incomplete pairing at `validate` instead, which forbids nothing the provider would have accepted.

> 💡 The instant must be within the retention window of whatever the job reads from — an Event Hub will not
> replay events it has already aged out, and the start silently begins wherever data actually exists.

</details>

<details><summary><strong>3 · The timestamp forms this module refuses</strong></summary>

```hcl
module "wrong_timestamp" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "CustomTime"

  # Legal ISO8601. NOT RFC3339. Rejected here.
  start_time = "2024-01-01T00:00:00"
}
```

> 🔴 **The provider would accept this and send the year 1.** It validates the value against the ISO8601
> grammar and then parses it with RFC3339 while **discarding the parse error** — so a value with no UTC
> offset, a basic-format offset (`+0100`), a basic-format datetime (`20240101T000000Z`) or a bare date
> (`2024-01-01`) passes validation, fails the parse in silence, and reaches Azure as the **zero time**. The
> apply succeeds and state records what you typed.

> 🔒 This module is deliberately stricter than the provider here. A wrong value that produces no signal is
> the one case where this suite refuses rather than reports — `the_provider_validates_a_broader_date_grammar_than_it_parses`
> is `true`. Write `"2024-01-01T00:00:00Z"` or `"2024-01-01T00:00:00+01:00"`.

</details>

<details><summary><strong>4 · Resume without gaps or duplicates</strong></summary>

```hcl
module "telemetry_resume" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "LastOutputEventTime"
}

output "needs_a_previous_run" {
  value = module.telemetry_resume.depends_on_a_previous_run
  # true
}
```

> 🔴 **This fails the first apply on a job that has never run.** The provider permits this mode only when
> Azure has a last-output time recorded, and refuses with "`start_mode` can only be set to
> `LastOutputEventTime` if this job was previously started".

> ⚠️ **That rule cannot be moved offline.** Whether a job has ever produced output is a property of the
> running service, not of any configuration — so unlike the `CustomTime` pairing, this module cannot check
> it and reports the exposure instead. It makes this mode a poor choice for a configuration that must be
> creatable from nothing.

</details>

<details><summary><strong>5 · A start_time the mode ignores</strong></summary>

```hcl
module "leftover" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "JobStartTime"
  start_time              = "2024-01-01T00:00:00Z"
}

output "ignored" {
  value = module.leftover.start_time_supplied_but_unused
  # true
}
```

> ⚠️ **This applies.** Only `CustomTime` reads `start_time`; the other two modes ignore it. The provider
> accepts the combination, so this module **reports** rather than refuses — refusing would reject a
> configuration the provider allows, and a `validation {}` failure blocks `terraform destroy` too.

> 💡 It usually means the mode was changed and the timestamp left behind.

</details>

<details><summary><strong>6 · Configured versus effective start time</strong></summary>

```hcl
module "telemetry_running" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "JobStartTime"
  # start_time deliberately omitted
}

output "start_times" {
  value = {
    configured = module.telemetry_running.start_time_configured # null
    effective  = module.telemetry_running.start_time_effective  # whatever Azure holds
    left_alone = module.telemetry_running.start_time_was_left_to_the_service
  }
}
```

> 🔴 **`start_time` is Optional AND Computed**, so omitting it does **not** clear it — the provider keeps
> whatever Azure returns. A null in configuration therefore does not mean the job has no start time, which
> is why this module emits the configured and effective values under separate names.

</details>

<details><summary><strong>7 · The ID that is not an ID</strong></summary>

```hcl
output "addresses" {
  value = {
    terraform_id = module.telemetry_running.id
    # ".../streamingJobs/job-telemetry/schedule/default" -- synthesised, NOT an ARM resource

    real_job_id = module.telemetry_running.stream_analytics_job_id
    # ".../streamingJobs/job-telemetry" -- the one to use as an RBAC scope
  }
}
```

> 🔴 `the_id_is_synthesised_and_is_not_an_arm_resource_id` is `true`. The provider appends a hardcoded
> `schedule/default` to the job's Resource ID because no such ARM resource exists. The value **looks** like
> a Resource ID and parses like one; it is not one.

> ⚠️ Passing it as an RBAC scope, a management-lock target, or to any data source that resolves a real
> resource will fail — or worse, silently resolve nothing. Use `stream_analytics_job_id`.

</details>

<details><summary><strong>8 · Stopping the pipeline on purpose</strong></summary>

```hcl
# Removing this module block, or running `terraform destroy`, STOPS the job.
# There is no separate "stopped" state to configure -- absence is stopped.
```

> 🔴 `applying_this_starts_the_job_and_destroying_it_stops_the_job` is `true`. A plan that shows this
> resource being destroyed is a plan to halt a running pipeline, and the plan output says only that a
> resource is being destroyed.

> 💡 Because a `module` block cannot carry `lifecycle`, a caller cannot add `prevent_destroy` here. Where
> that protection matters, put a **`CanNotDelete` management lock on the job** — noting that a lock prevents
> deletion, not a stop issued through the job's own API.

</details>

<details><summary><strong>9 · What must exist before a start succeeds</strong></summary>

```hcl
module "telemetry_running" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "JobStartTime"

  depends_on = [
    module.telemetry_input,
    module.results_output,
  ]
}
```

> 🔴 `nothing_here_creates_or_configures_the_job` is `true`. The job's inputs, outputs and transformation
> query are all owned elsewhere and must be in place first — a start against an incomplete job fails in the
> **service**, after the apply has already begun.

> 💡 The `depends_on` is doing real work here. Terraform sees no dependency between a job's inputs and its
> run state, so without it the start can be ordered before the inputs exist.

</details>

<details><summary><strong>10 · Why a clean plan is not proof the job is running</strong></summary>

```hcl
output "run_state_caveat" {
  value = module.telemetry_running.stopping_the_job_outside_terraform_is_invisible
  # true
}
```

> 🔴 This is a virtual resource: Terraform's record of it is the fact that it once issued a start, and the
> provider's read inspects the job rather than a schedule record. A job stopped in the portal — or one that
> failed and stopped itself — does not necessarily show as a change here.

> ⚠️ So a clean plan is **not** evidence that the pipeline is running. Check the job's own state, or a
> monitor on it, for that.

</details>

<details><summary><strong>11 · Timeouts that bound a real start and stop</strong></summary>

```hcl
module "telemetry_running" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "JobStartTime"

  timeouts = {
    create = "45m"
    read   = "5m"
    update = "45m"
    delete = "45m"
  }
}
```

> ✅ `all_four_timeouts_are_honoured_here` is `true`. Worth stating because it is not uniform across the
> family: the blob **reference input** declares the same four fields and routes every function through the
> create/update helper, which leaves its `read` and `delete` inert.

> 💡 These are the only timeouts in this family that bound a genuinely long operation. A start and a stop are
> both polled to completion, and a large job can take minutes to reach the running state — so the 30m
> defaults are a real allowance rather than headroom.

</details>

<details><summary><strong>12 · Several jobs started together</strong></summary>

```hcl
module "pipelines_running" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"
  for_each = module.jobs

  stream_analytics_job_id = each.value.id
  start_mode              = "JobStartTime"
}
```

> 💡 `for_each` over a keyed map rather than `count`, so removing one job never re-indexes the rest — which
> matters more than usual here, because a re-index would stop and start the wrong pipelines.

> 💸 Every entry is a running job with its own streaming-unit charge.

</details>

<details><summary><strong>13 · Importing an already-running job</strong></summary>

```hcl
import {
  to = module.telemetry_running.azurerm_stream_analytics_job_schedule.this
  id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-streaming/providers/Microsoft.StreamAnalytics/streamingJobs/job-telemetry/schedule/default"
}
```

> ⚠️ Note the **hardcoded `schedule/default`** — the import ID is the synthesised one, not the job's.

> 🔴 `there_is_no_import_guard_on_this_resource` is `true`. Unlike every other resource in this family, the
> create does not refuse when the thing already exists — so applying without importing against an
> already-running job simply issues another start rather than telling you to import. Import is still the
> right move if you want Terraform to own the run state.

</details>

<details><summary><strong>14 · 🏗️ End-to-end composition</strong></summary>

```hcl
module "rg" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-streaming"
  location = "eastus"
}

module "events" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-eventhub-namespace.git?ref=v1.0.0"

  name                = "evhns-telemetry-01"
  resource_group_name = module.rg.name
  location            = module.rg.location
}

module "job" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job.git?ref=v1.0.0"

  name                = "job-telemetry"
  resource_group_name = module.rg.name
  location            = module.rg.location

  transformation_query = <<-QUERY
    SELECT
      deviceId,
      AVG(temperature) AS avgTemperature
    INTO [out-results]
    FROM [in-telemetry]
    GROUP BY deviceId, TumblingWindow(minute, 5)
  QUERY
}

module "telemetry_input" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-stream-input-eventhub-v2.git?ref=v1.0.0"

  name                    = "in-telemetry"
  stream_analytics_job_id = module.job.id

  servicebus_namespace         = module.events.name
  eventhub_name                = "telemetry"
  eventhub_consumer_group_name = "sa-telemetry"

  serialization = {
    type     = "Json"
    encoding = "UTF8"
  }
}

module "results_output" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-eventhub.git?ref=v1.0.0"

  name                      = "out-results"
  stream_analytics_job_name = module.job.name
  resource_group_name       = module.rg.name

  servicebus_namespace = module.events.name
  eventhub_name        = "results"

  serialization = {
    type     = "Json"
    encoding = "UTF8"
    format   = "LineSeparated"
  }
}

module "telemetry_running" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job-schedule.git?ref=v1.0.0"

  stream_analytics_job_id = module.job.id
  start_mode              = "JobStartTime"

  depends_on = [
    module.telemetry_input,
    module.results_output,
  ]
}

output "pipeline" {
  value = {
    job_id      = module.telemetry_running.stream_analytics_job_id
    start_mode  = module.telemetry_running.start_mode
    is_billing  = module.telemetry_running.a_running_job_bills_whether_or_not_events_arrive
    last_output = module.telemetry_running.last_output_time
  }
}
```

> 🔴 **This composition ends by starting a billing pipeline.** The schedule module is deliberately last and
> deliberately carries a `depends_on`: Terraform sees no dependency between a job's inputs and its run state,
> and a start against an incomplete job fails in the service.

> ⚠️ A `terraform destroy` of this composition stops the job *and* removes everything else. A destroy
> targeted at the schedule module alone stops the job and leaves the rest — which is usually what you want
> for a planned pause.

</details>

---

## 📥 Inputs

**Identity** — `stream_analytics_job_id` (required, force-new; the whole of the identity).
**Run state** — `start_mode` (required), `start_time` (optional, RFC3339, required for `CustomTime`).
**Tail** — `timeouts`.

<details><summary><strong>Full schemas</strong></summary>

```hcl
variable "start_mode" {
  type = string # CustomTime | JobStartTime | LastOutputEventTime
}

variable "start_time" {
  type    = string # RFC3339 WITH an offset; stricter than the provider, deliberately
  default = null   # Optional AND Computed on the provider -- omitting does not clear
}

variable "timeouts" {
  type = object({
    create = optional(string) # bounds a real job START
    read   = optional(string)
    update = optional(string)
    delete = optional(string) # bounds a real job STOP
  })
  default = null
}
```

</details>

---

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Terraform's synthesised ID | **not** an ARM Resource ID |
| `stream_analytics_job_id` | The job's real Resource ID | RBAC scope |
| `stream_analytics_job_name` | Parsed from the job ID | |
| `resource_group_name` | Parsed from the job ID | |
| `start_mode` | Where the job begins reading | |
| `start_time_configured` | What configuration supplied | may be null |
| `start_time_effective` | What Azure returned | O+C |
| `start_time_was_left_to_the_service` | True when omitted | |
| `last_output_time` | When the job last produced output | |
| `start_time_supplied_but_unused` | A timestamp the mode ignores | reported |
| `depends_on_a_previous_run` | True for `LastOutputEventTime` | |
| `applying_this_starts_the_job_and_destroying_it_stops_the_job` | Constant `true` | |
| `a_running_job_bills_whether_or_not_events_arrive` | Constant `true` | |
| `the_id_is_synthesised_and_is_not_an_arm_resource_id` | Constant `true` | |
| `there_is_no_import_guard_on_this_resource` | Constant `true` | |
| `the_custom_time_pairing_is_enforced_here_and_the_previous_run_rule_cannot_be` | Constant `true` | |
| `the_provider_validates_a_broader_date_grammar_than_it_parses` | Constant `true` | |
| `nothing_here_creates_or_configures_the_job` | Constant `true` | |
| `stopping_the_job_outside_terraform_is_invisible` | Constant `true` | |
| `all_four_timeouts_are_honoured_here` | Constant `true` | |
| `force_new_fields` | The job ID alone | |
| `fields_azure_returns_on_read` | Where drift is visible | |
| `this_resource_supports_no_azure_resource_tags` | Constant `true` | |

---

## 🧠 Architecture Notes

**This is a switch, not a record, and everything else follows from that.** The provider's create calls the
streaming job's start operation and its delete calls stop. There is no ARM resource behind the Terraform
address — the provider's own source describes it as virtual and hardcodes the last ID segment. So the `id`
this module emits looks like a Resource ID and is not one; a `destroy` halts a pipeline rather than removing
a configuration; and a replacement means a stop followed by a start.

**The cost consequence is separate from the lifecycle one, and is emitted separately.** A Stream Analytics
job charges for its provisioned streaming units for as long as it is running, independently of throughput.
An idle running job costs what a busy one costs. Because this resource is what puts the job in that state,
an apply here begins a charge — and nothing in the plan output says so.

**Two cross-field rules, treated differently on principle.** The provider enforces both inside its create
function at apply. `CustomTime` requires `start_time`: that is a statement about the configuration, so this
module mirrors it at `validate` and the failure arrives early, forbidding nothing the provider would have
accepted. `LastOutputEventTime` requires the job to have produced output before: that is a statement about
the running service, which no Terraform configuration can express, so it cannot be moved offline at any cost
and is reported through `depends_on_a_previous_run` instead. The distinction is not a compromise — it is what
separates a rule that *can* be checked from one that cannot.

**The module is deliberately stricter than the provider on one field, and only one.** The house rule is to
enforce what the provider enforces and document what it does not. `start_time` is the exception, because the
provider validates the broad ISO8601 grammar and then parses RFC3339 while **discarding the parse error** —
so four legal-ISO8601 shapes are accepted, silently fail to parse, and reach Azure as the zero time. That
produces state and reality that disagree with no signal at all, which is the one case where this suite
refuses rather than reports. The error message says why the module is stricter, so the divergence does not
read as arbitrary.

**Optional-and-Computed means omitting is not clearing.** `start_time` carries both flags, with an explicit
provider comment that no sensible default exists. Omitting the argument preserves whatever Azure holds, so a
null in configuration is not evidence that the job has no start time. The module emits
`start_time_configured` and `start_time_effective` separately for exactly that reason.

**There is no import guard, which is unusual enough to state.** Four of the five guard shapes in this
provider appear elsewhere in this family; this resource has none. The create reads the job only to inspect
its last-output time and never raises a requires-import error, so applying against an already-running job
issues another start rather than telling you to import.

---

## 🧱 Design Principles

| Concern | This module's position | Why |
|---|---|---|
| Lifecycle | 🔴 the start/stop behaviour is emitted as a constant, in the overview, and in the badge | a `destroy` here halts a pipeline and nothing else says so |
| Cost | 💸 emitted as its own constant, separate from lifecycle | a reader scanning for cost exposure should not have to infer it |
| Identity | the synthesised `id` is emitted **with** a warning, and the real job ID beside it | suppressing it would hide a value callers legitimately need |
| Enforcement | mirror the configuration rule; report the runtime-state one | one can be checked offline and one cannot, at any cost |
| Strictness | refuse the date forms the provider accepts and silently discards | state and reality disagreeing with no signal is the refuse case |
| Reporting | a `start_time` the mode ignores is reported, not refused | the provider accepts it, and refusing would block `destroy` |

> 🔒 There is no secret on this resource and therefore no secure-by-default question to answer. The security
> property that *does* matter is the permission set: start and stop are operational rights, and this module's
> permissions table says so rather than folding them into a Contributor grant.

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin the module with `?ref=v1.0.0` — never a branch. This module is plan-only from a workstation; a human
applies from CI. **Read the plan carefully before applying or destroying this one in particular** — the
resource being created or destroyed is a running pipeline.

---

## 🧪 Testing

`terraform validate` and `terraform fmt -check` are the offline proof gate. All 5 `validation {}` blocks fire
at plan, including the `CustomTime` pairing that the provider itself defers to apply. Each was exercised
with a negative fixture that fires it and a fully-populated positive fixture that does not, driven from
`.tfvars` files through `terraform console` — which, unlike `terraform validate` on a *calling* configuration,
does evaluate root-module variable validations. The cross-field negative supplies a **valid** `start_mode` so
the pairing check is reached rather than suppressed by an unrelated failure, and four separate negatives
cover the ISO8601-but-not-RFC3339 forms — each one a value the provider would have accepted.

What only a real `plan`/`apply` exercises: whether the job exists, whether its inputs, outputs and query are
valid, and whether the job has produced output before.

What **nothing** exercises, at any stage: whether the job is *currently* running. This is a virtual resource
and its read inspects the job rather than a schedule record, which is why
`stopping_the_job_outside_terraform_is_invisible` is emitted rather than assumed.

---

## 💬 Example Output

```
id                                 = "/subscriptions/.../streamingJobs/job-telemetry/schedule/default"
stream_analytics_job_id            = "/subscriptions/.../streamingJobs/job-telemetry"
stream_analytics_job_name          = "job-telemetry"
start_mode                         = "JobStartTime"
start_time_configured              = null
start_time_effective               = "2024-06-01T09:15:00Z"
start_time_was_left_to_the_service = true
last_output_time                   = "2024-06-01T09:20:00Z"
depends_on_a_previous_run          = false
force_new_fields                   = ["stream_analytics_job_id"]
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| A destroy stopped a production pipeline | That is what delete does on this resource | `applying_this_starts_the_job_and_destroying_it_stops_the_job` is `true`; use a management lock on the job |
| The bill went up after an apply | The job is now running and charges for its streaming units | `a_running_job_bills_whether_or_not_events_arrive` is `true` |
| `start_mode can only be set to LastOutputEventTime if this job was previously started` | The job has never produced output | Use `JobStartTime` for a first run; the rule is runtime state and cannot be checked offline |
| `start_time must be an RFC3339 timestamp` | A legal ISO8601 value without an offset, or in basic format | Add the offset; the provider would have accepted it and sent the year 1 |
| `start_mode is "CustomTime", which requires start_time` | The pairing is incomplete | Supply the timestamp, or use `JobStartTime` |
| The job started from an unexpected point | `start_time` was omitted and the field is Optional AND Computed | Compare `start_time_configured` with `start_time_effective` |
| An ID was rejected as an RBAC scope | The `id` output is synthesised and is not an ARM Resource ID | Use `stream_analytics_job_id` |
| The plan is clean but the job is not running | The read inspects the job, not a schedule record | `stopping_the_job_outside_terraform_is_invisible` is `true`; check the job |
| An apply against a running job did not refuse | This resource has no import guard | Expected; `there_is_no_import_guard_on_this_resource` is `true` |
| The start failed in the service | The job's inputs, outputs or query are incomplete | Order the schedule after them with `depends_on` |

---

## 🔗 Related Docs

- [`azurerm_stream_analytics_job_schedule`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/stream_analytics_job_schedule)
- [`azurerm_stream_analytics_job`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/stream_analytics_job)
- [Start an Azure Stream Analytics job](https://learn.microsoft.com/azure/stream-analytics/start-job)
- Sibling modules: `terraform-azurerm-stream-analytics-job`,
  `terraform-azurerm-stream-analytics-job-storage-account`,
  `terraform-azurerm-stream-analytics-stream-input-eventhub-v2`,
  `terraform-azurerm-stream-analytics-output-eventhub`, `terraform-azurerm-eventhub-namespace`
- This module's `SCOPE.md`

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
