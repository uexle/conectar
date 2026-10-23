class ApplicationJob < ActiveJob::Base
  # What a job changes is audited as `job`, not as the request that enqueued it.
  around_perform { |_job, block| Current.set(source: "job", session: nil, api_user: nil, &block) }

  # Automatically retry jobs that encountered a deadlock
  # retry_on ActiveRecord::Deadlocked

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError
end
