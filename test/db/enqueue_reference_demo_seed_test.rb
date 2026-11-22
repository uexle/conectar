require "test_helper"
require Rails.root.join("db/migrate/20261122010000_enqueue_reference_demo_seed")

class EnqueueReferenceDemoSeedTest < ActiveJob::TestCase
  test "enqueues one job in production with a delay for the boot" do
    freeze_time do
      with_rails_environment("production") do
        assert_enqueued_jobs 1, only: Platform::ReferenceDemoSeedJob do
          assert_enqueued_with(job: Platform::ReferenceDemoSeedJob, args: [], at: 2.minutes.from_now) do
            EnqueueReferenceDemoSeed.new.up
          end
        end
      end
    end
  end

  test "enqueues nothing outside production or on rollback" do
    assert_no_enqueued_jobs do
      EnqueueReferenceDemoSeed.new.up
      with_rails_environment("production") { EnqueueReferenceDemoSeed.new.down }
    end
  end

  test "a queue exception warns without interrupting the migration or logging the error details" do
    adapter = Platform::ReferenceDemoSeedJob.queue_adapter
    original = adapter.method(:enqueue_at)
    adapter.define_singleton_method(:enqueue_at) { |*, **| raise "Queue backend failure details" }
    output = StringIO.new
    logger = ActiveSupport::Logger.new(output)
    Rails.logger.broadcast_to(logger)

    with_rails_environment("production") { EnqueueReferenceDemoSeed.new.up }

    assert_equal 1, output.string.scan("[reference_demo] Could not enqueue the demo seed").size
    assert_not_includes output.string, "Queue backend failure details"
  ensure
    adapter.define_singleton_method(:enqueue_at, original)
    Rails.logger.stop_broadcasting_to(logger)
  end

  private

  def with_rails_environment(environment)
    previous = Rails.env
    Rails.env = environment
    yield
  ensure
    Rails.env = previous
  end
end
