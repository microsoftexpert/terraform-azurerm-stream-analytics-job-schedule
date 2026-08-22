###############################################################################
# Identity
#
# The `id` below is NOT an ARM Resource ID. See the constant output
# `the_id_is_synthesised_and_is_not_an_arm_resource_id`. The job's real ID is
# emitted separately as `stream_analytics_job_id`.
###############################################################################

output "id" {
  description = "Terraform's ID for this record, in the form /subscriptions/SUB/resourceGroups/RG/providers/Microsoft.StreamAnalytics/streamingJobs/JOB/schedule/default. It LOOKS like an ARM Resource ID and is not one: the provider synthesises it by appending a hardcoded schedule/default to the job's own ID, because no such ARM resource exists. Do not use it as an RBAC scope, a management-lock target, or an argument to anything expecting a real Resource ID -- use stream_analytics_job_id for that."
  value       = azurerm_stream_analytics_job_schedule.this.id
}

output "stream_analytics_job_id" {
  description = "Resource ID of the Stream Analytics job this record starts and stops, echoed as supplied. This is the REAL ARM Resource ID -- the one to use as an RBAC scope for the streamingJobs start and stop permissions, and the one to pass to anything expecting a job."
  value       = azurerm_stream_analytics_job_schedule.this.stream_analytics_job_id
}

output "stream_analytics_job_name" {
  description = "Name of the Stream Analytics job, parsed from the supplied job ID. Emitted so a composition can label or reference the job without re-splitting the ID itself."
  value       = element(split("/", var.stream_analytics_job_id), 8)
}

output "resource_group_name" {
  description = "Name of the resource group holding the job, parsed from the supplied job ID."
  value       = element(split("/", var.stream_analytics_job_id), 4)
}

###############################################################################
# Schedule
###############################################################################

output "start_mode" {
  description = "Where in the event stream the job begins reading: CustomTime, JobStartTime or LastOutputEventTime."
  value       = azurerm_stream_analytics_job_schedule.this.start_mode
}

output "start_time_configured" {
  description = "The start time as supplied in configuration, or null when none was given. Emitted separately from start_time_effective because the provider marks the field Optional AND Computed: a null here means the configuration said nothing, NOT that the job has no start time."
  value       = var.start_time
}

output "start_time_effective" {
  description = "The start time the provider read back from Azure, which is what the job is actually using. This differs from start_time_configured whenever the argument was omitted -- the field is Optional and Computed, so omitting it preserves whatever the service already held rather than clearing it. Compare the two before concluding that a job has no configured start."
  value       = azurerm_stream_analytics_job_schedule.this.start_time
}

output "start_time_was_left_to_the_service" {
  description = "True when no start_time was supplied in configuration. Because the field is Optional and Computed, that does not mean the job has none -- it means the provider kept whatever Azure returned. The value in use is start_time_effective."
  value       = var.start_time == null
}

output "last_output_time" {
  description = "The last time this job produced output, as reported by Azure, or an empty value if it never has. This is the field that decides whether start_mode = \"LastOutputEventTime\" is usable at all: the provider refuses that mode when Azure has no last-output time recorded."
  value       = azurerm_stream_analytics_job_schedule.this.last_output_time
}

output "start_time_supplied_but_unused" {
  description = "True when a start_time was supplied alongside a start_mode that does not read it -- that is, anything other than CustomTime. The provider accepts this and simply ignores the value, so it is REPORTED rather than refused: refusing would reject a configuration the provider allows, and a validation failure blocks terraform destroy as well as apply. It is still worth seeing, because it usually means the mode was changed and the timestamp left behind."
  value       = var.start_time != null && azurerm_stream_analytics_job_schedule.this.start_mode != "CustomTime"
}

output "depends_on_a_previous_run" {
  description = "True when start_mode is \"LastOutputEventTime\", which the provider permits only if the job has produced output before. That is a property of the running service and not of any configuration, so this module cannot check it -- the apply fails with \"`start_mode` can only be set to `LastOutputEventTime` if this job was previously started\". On a job that has never run, this mode always fails the first apply, which makes it a poor choice for a configuration that must be creatable from nothing."
  value       = azurerm_stream_analytics_job_schedule.this.start_mode == "LastOutputEventTime"
}

###############################################################################
# Facts that are consequential, invisible in state, and inferable from nothing
# else. Each was confirmed against the provider source at the pinned 4.x line.
###############################################################################

output "applying_this_starts_the_job_and_destroying_it_stops_the_job" {
  description = "Always true, and it is the single most important thing to know about this resource. Its create function calls the streaming job's START operation and polls to completion; its delete function calls STOP. Nothing is created and nothing is deleted -- this is a run-state switch wearing the name of a configuration resource. So `terraform apply` starts a job and `terraform destroy` stops one, and a plan that shows this resource being destroyed is a plan to stop a running pipeline."
  value       = true
}

output "a_running_job_bills_whether_or_not_events_arrive" {
  description = "Always true, and it is the consequence of the above that reaches a bill. A Stream Analytics job charges for its provisioned streaming units for as long as it is in the running state, independently of how many events it processes -- an idle running job is a full-price running job. Because this resource is what starts the job, an apply here begins that charge and a destroy ends it. Nothing in the plan output says so."
  value       = true
}

output "the_id_is_synthesised_and_is_not_an_arm_resource_id" {
  description = "Always true. The provider builds this record's ID by appending a hardcoded \"schedule/default\" to the streaming job's Resource ID -- its own source describes the resource as virtual and the segment as hardcoded. No ARM resource exists at that path. The id output therefore looks like a Resource ID, parses like one, and is not one: it is not an RBAC scope, not a valid management-lock target, and not accepted by anything that resolves a real resource. Use stream_analytics_job_id wherever a real ID is wanted."
  value       = true
}

output "there_is_no_import_guard_on_this_resource" {
  description = "Always true, and it is the rarest of the five guard shapes in this provider: none at all. The create function does read the job, but only to inspect its last-output time -- it never checks whether a schedule already exists and never raises the usual requires-import error. So applying this against a job that is already running issues another start rather than refusing. Every other resource in this family guards its create in some form; this one does not."
  value       = true
}

output "the_custom_time_pairing_is_enforced_here_and_the_previous_run_rule_cannot_be" {
  description = "Always true, and it explains why two rules that look alike are treated differently. Both are cross-field checks the provider makes inside its create function at apply. But \"CustomTime requires start_time\" is a statement about the configuration, so this module mirrors it at plan and the failure arrives early. \"LastOutputEventTime requires a previous run\" is a statement about the running service -- no Terraform configuration can express whether a job has ever produced output -- so it cannot be moved offline at any cost, and this module reports the exposure through depends_on_a_previous_run instead."
  value       = true
}

output "the_provider_validates_a_broader_date_grammar_than_it_parses" {
  description = "Always true, and it is why this module is stricter than the provider on start_time. The provider validates the value against the ISO8601 grammar and then parses it with RFC3339, DISCARDING the parse error. ISO8601 is the broader of the two, so a value with no UTC offset, a basic-format offset, or a date alone passes validation, fails the parse in silence, and is sent to Azure as the ZERO TIME. The apply succeeds, state records what you wrote, and the service received the year 1. This module refuses those forms, because a wrong value that produces no signal is the one case where refusing beats reporting."
  value       = true
}

output "nothing_here_creates_or_configures_the_job" {
  description = "Always true. This record does not create the Stream Analytics job, define its inputs or outputs, or supply its transformation query -- all of those are owned elsewhere and must exist before a start can succeed. Starting a job whose query references an input that does not exist fails in the service, not in Terraform."
  value       = true
}

output "stopping_the_job_outside_terraform_is_invisible" {
  description = "Always true, and it follows from this being a virtual resource. Terraform's record of the schedule is the fact that it once issued a start; the provider's read inspects the job rather than a schedule record. A job stopped in the portal, or one that failed and stopped itself, does not necessarily show as a change here -- so a clean plan is not evidence that the pipeline is running. Check the job's own state for that."
  value       = true
}

output "all_four_timeouts_are_honoured_here" {
  description = "Always true. This resource is written against the provider's typed resource framework, which gives each operation its own timeout, so create, read, update and delete all mean what they say. Worth stating because it is not uniform across this family: the blob REFERENCE input declares the same four fields and routes every one of its functions through the create/update helper, which makes its read and delete timeouts inert. Note also that here the create and delete timeouts bound a real job START and STOP, both polled to completion -- not a record write."
  value       = true
}

output "force_new_fields" {
  description = "The arguments that force replacement rather than an in-place update. Only one: the job ID, which is the whole of this record's identity. Note what replacement MEANS on this resource -- because create starts the job and delete stops it, a replacement is a stop followed by a start, not a rewrite of a record."
  value       = ["stream_analytics_job_id"]
}

output "fields_azure_returns_on_read" {
  description = "The arguments and attributes the provider re-reads from Azure and can therefore report on. Note that start_time appears here because it is Optional AND Computed: the value in state after a read is the service's, not necessarily the configuration's."
  value = [
    "start_mode",
    "start_time",
    "last_output_time",
  ]
}

output "this_resource_supports_no_azure_resource_tags" {
  description = "Always true. The pinned 4.x schema exposes no tags argument on this resource -- confirmed field by field -- and it would have nowhere to put them, since no ARM resource is created. Apply tagging policy to the Stream Analytics job, which does carry tags."
  value       = true
}
