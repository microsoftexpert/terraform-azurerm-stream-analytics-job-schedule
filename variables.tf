###############################################################################
# azurerm_stream_analytics_job_schedule
#
#   SIX FACTS THAT DECIDE HOW THIS MODULE IS WRITTEN. Each was confirmed
#   against the pinned 4.x provider schema and this resource's source.
#
#   1. THIS RESOURCE IS A RUN-STATE SWITCH, NOT A CONFIGURATION RECORD. Its
#      create function calls the streaming job's START operation and its
#      delete function calls STOP. Nothing is created and nothing is deleted:
#      `terraform apply` STARTS the job and `terraform destroy` STOPS it. A
#      running Stream Analytics job bills for its streaming units whether or
#      not any events arrive, so an apply here begins a charge and a destroy
#      ends one.
#
#   2. IT IS A VIRTUAL RESOURCE AND ITS ID IS SYNTHESISED. The provider builds
#      the ID by appending a hardcoded "schedule/default" to the job's own
#      Resource ID -- its source says so in as many words. There is no such
#      ARM resource, so the id this module emits is NOT usable as an RBAC
#      scope, a lock target, or anything else that expects a real Resource ID.
#      It is a Terraform address and nothing more. The job's real ID is
#      emitted separately.
#
#   3. THERE IS NO IMPORT GUARD. The provider reads the job during create, but
#      only to inspect its last output time -- it never refuses because a
#      schedule already exists. Applying this against an already-started job
#      issues another start.
#
#   4. ONE CROSS-FIELD RULE IS PURE CONFIGURATION AND ONE IS RUNTIME STATE, and
#      the module treats them differently. `start_mode = "CustomTime"` requires
#      `start_time`, which is knowable offline and is ENFORCED here.
#      `start_mode = "LastOutputEventTime"` requires the job to have produced
#      output BEFORE, which is a property of the running service that no
#      configuration can express -- so it is REPORTED and left to apply.
#
#   5. THE PROVIDER VALIDATES A BROADER DATE GRAMMAR THAN IT PARSES, AND
#      DISCARDS THE PARSE ERROR. `start_time` is checked against ISO8601 and
#      then parsed as RFC3339 with the error thrown away, so a legal ISO8601
#      value that is not RFC3339 -- one with no UTC offset, a basic-format
#      offset, or a date alone -- is accepted and sent as the ZERO TIME. This
#      module refuses those forms, because the result is state and reality
#      disagreeing with no signal at all.
#
#   6. THIS RESOURCE SUPPORTS NO AZURE RESOURCE TAGS and no `location`.
#      Confirmed field by field against the pinned schema. Tag the Stream
#      Analytics job instead. The universal tail is `timeouts` only.
###############################################################################

variable "stream_analytics_job_id" {
  description = <<-EOT
    Resource ID of the Stream Analytics job to start. REQUIRED and FORCE-NEW.

    THIS IS THE JOB THIS RESOURCE STARTS AND STOPS. There is no `name` argument: a job has at most one
    schedule, and the provider hardcodes the last ID segment, so this argument alone identifies the record.

    The provider validates it with its own Streaming Job ID validator, so a malformed or wrong-type ID is
    caught at plan rather than at apply.

    NOTHING HERE VERIFIES THAT THE JOB EXISTS. Worse, on the `LastOutputEventTime` path the provider reads
    the job and then dereferences the response without checking that anything came back -- so pointing this
    at a job that does not exist, with that start mode, fails inside the provider rather than with a clean
    message. Pass a real job ID; the anchored check below catches the shape, not the existence.
  EOT
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]StreamAnalytics/streamingJobs/[^/]+$", var.stream_analytics_job_id))
    error_message = "stream_analytics_job_id must be a full Streaming Job Resource ID of the form /subscriptions/SUB/resourceGroups/RG/providers/Microsoft.StreamAnalytics/streamingJobs/JOB -- this mirrors the provider's own ID validator. The pattern is anchored at both ends deliberately: a longer ID that merely STARTS with a job ID, such as one of the job's own inputs or outputs, is a different resource and is rejected here. Pass the stream-analytics-job module's `id` output."
  }
}

variable "start_mode" {
  description = <<-EOT
    Where in the event stream the job begins reading when it starts. REQUIRED.

    THE THREE VALUES, AND WHAT EACH COSTS YOU:

      "JobStartTime"         -- begin at the moment the job starts. Events that arrived earlier are not
                                processed. The simplest choice and the usual one for a new pipeline.
      "CustomTime"           -- begin at the instant given in `start_time`. Used to backfill, or to resume
                                from a known point. REQUIRES `start_time`, which this module enforces.
      "LastOutputEventTime"  -- resume from where the job last produced output, so nothing is processed
                                twice and nothing is skipped. REQUIRES THAT THE JOB HAS RUN BEFORE.

    THE LAST ONE IS A RUNTIME PRECONDITION, NOT A CONFIGURATION ONE. The provider checks whether the job has
    a recorded last-output time and refuses at APPLY if it does not, with "`start_mode` can only be set to
    `LastOutputEventTime` if this job was previously started". No Terraform configuration can express whether
    a job has ever produced output, so this module cannot check it -- it reports the exposure instead. On a
    brand-new job that value is always absent, so this mode always fails the first apply.

    The provider accepts exactly these three values, case-sensitively.
  EOT
  type        = string

  validation {
    condition     = contains(["CustomTime", "JobStartTime", "LastOutputEventTime"], var.start_mode)
    error_message = "start_mode must be exactly one of: CustomTime, JobStartTime, LastOutputEventTime -- case-sensitively, as the provider lists them. Note that \"LastOutputEventTime\" additionally requires the job to have produced output on a previous run, which is a property of the service rather than of this configuration and is therefore checked at apply, not here."
  }
}

variable "start_time" {
  description = <<-EOT
    The instant the job should begin reading from, as an RFC3339 timestamp. OPTIONAL, and meaningful only
    when `start_mode` is "CustomTime".

    REQUIRED WHEN `start_mode` IS "CustomTime". The provider enforces that in its create function, at APPLY,
    with "`start_time` must be specified if `start_mode` is set to `CustomTime`". This module enforces the
    same pairing at plan, which forbids nothing the provider would have accepted and moves the failure
    earlier.

    WRITE IT AS RFC3339, WITH AN OFFSET -- "2024-01-01T00:00:00Z" or "2024-01-01T00:00:00+01:00".

    THIS MODULE IS STRICTER THAN THE PROVIDER HERE, ON PURPOSE. The provider validates the value against the
    ISO8601 grammar and then parses it as RFC3339 while DISCARDING the parse error. ISO8601 is the broader of
    the two, so a value such as "2024-01-01T00:00:00" (no offset), "2024-01-01T00:00:00+0100" (basic-format
    offset), "20240101T000000Z" (basic format) or "2024-01-01" (date only) passes the provider's check, fails
    the parse silently, and is sent to Azure as the ZERO TIME. The apply succeeds, Terraform stores what you
    wrote, and the service received the year 1. That is state and reality disagreeing with no signal, which
    is the one case where this suite refuses rather than reports.

    THE FIELD IS OPTIONAL AND COMPUTED. Omitting it does not clear a value the service already holds -- when
    the argument is absent the provider keeps whatever Azure returns. So `start_time` being unset in
    configuration does not mean the job has no start time, and this module emits the configured value and the
    read-back value separately so the two can be told apart.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.start_time == null ? true : can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}[Tt][0-9]{2}:[0-9]{2}:[0-9]{2}([.][0-9]+)?([Zz]|[+-][0-9]{2}:[0-9]{2})$", var.start_time))
    error_message = "start_time must be an RFC3339 timestamp with an explicit UTC offset -- for example \"2024-01-01T00:00:00Z\" or \"2024-01-01T00:00:00+01:00\". THIS IS STRICTER THAN THE PROVIDER AND DELIBERATELY SO: the provider validates the broader ISO8601 grammar and then parses the value as RFC3339 while throwing that parse error away, so a form such as \"2024-01-01T00:00:00\", \"2024-01-01T00:00:00+0100\", \"20240101T000000Z\" or \"2024-01-01\" is accepted, silently fails to parse, and is sent to Azure as the ZERO TIME. The apply then succeeds with a start time in the year 1 while state shows what you typed."
  }

  validation {
    condition     = var.start_time == null ? true : var.start_time == trimspace(var.start_time)
    error_message = "start_time has leading or trailing whitespace. The provider does not trim it before parsing, so the surrounding space is part of the value the timestamp grammar is applied to."
  }

  # The CustomTime pairing is PLACED here rather than on `start_mode`, because a
  # validation condition must reference its own variable and this side is the one
  # that is missing. The message therefore names `start_mode`, which the caller may
  # not have been editing -- that is expected for a cross-field rule.
  validation {
    condition     = var.start_mode != "CustomTime" || var.start_time != null
    error_message = "start_mode is \"CustomTime\", which requires start_time. The provider enforces this in its create function -- at APPLY -- with \"`start_time` must be specified if `start_mode` is set to `CustomTime`\". This module raises it at plan instead, which forbids nothing the provider would have accepted. Supply an RFC3339 timestamp, or choose \"JobStartTime\" to begin at the moment the job starts."
  }

  # The inverse is NOT enforced. A start_time supplied alongside JobStartTime or
  # LastOutputEventTime is accepted by the provider and simply not read, so refusing
  # it would reject a configuration the provider allows -- and a validation failure
  # blocks terraform destroy as well as apply. It is reported through an output.
}

###############################################################################
# Universal tail
#   azurerm_stream_analytics_job_schedule exposes NO `tags` argument in the
#   pinned 4.x schema -- confirmed field by field against it -- so the tail is
#   `timeouts` only. Tag the Stream Analytics job instead. There is no
#   `location`: this is a virtual record on the job.
###############################################################################

variable "timeouts" {
  description = <<-EOT
    Optional per-operation timeouts as Go duration strings such as "30m" or "1h30m". Leave null for the
    provider defaults, which on this resource are create 30m, read 5m, update 30m and delete 30m.

    ALL FOUR ARE HONOURED HERE, because this resource is written against the provider's typed resource
    framework and each operation takes its deadline from the matching helper. That is worth stating because
    it is not uniform across this family: the blob REFERENCE input declares the same four fields and routes
    every function through the create/update helper, which leaves its `read` and `delete` inert.

    THESE TIMEOUTS BOUND A JOB START AND A JOB STOP, not a record write. Both are long-running operations
    that the provider polls to completion, and a large job can take minutes to reach the running state -- so
    the 30m defaults here are a real allowance rather than the headroom they are on the input and output
    resources.

    A key not declared in this object type is silently DISCARDED by Terraform's type conversion rather than
    reported, so a misspelled key produces no error and no timeout. Check the spelling.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
