###############################################################################
# The run-state of an existing Stream Analytics job.
#
# The keystone is named `this` per this module suite's standalone-module
# convention -- but note what it keystones. This resource creates nothing:
# its create STARTS the job and its delete STOPS it. The job itself, its
# inputs, its outputs and its transformation query are all owned elsewhere.
#
# There is no `name` argument. A job has at most one schedule and the provider
# hardcodes the last ID segment, so `stream_analytics_job_id` alone identifies
# the record.
#
# `start_time` is passed through as null unless supplied. The field is
# Optional AND Computed on the provider, so a null here means "leave whatever
# Azure holds" rather than "clear it".
###############################################################################

resource "azurerm_stream_analytics_job_schedule" "this" {
  stream_analytics_job_id = var.stream_analytics_job_id

  start_mode = var.start_mode
  start_time = var.start_time

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
