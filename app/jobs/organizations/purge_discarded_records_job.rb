# The record trash of one tenant (ADR 0010): what has been there for more than 30 days is deleted for
# good. Enqueued inside each tenant by `config/recurring.yml` (`with_each_tenant`), like the other purges.
class Organizations::PurgeDiscardedRecordsJob < ApplicationJob
  def perform
    Organizations::Model::Entry.purge_discarded
  end
end
