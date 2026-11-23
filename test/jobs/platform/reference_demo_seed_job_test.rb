require "test_helper"

class Platform::ReferenceDemoSeedJobTest < ActiveJob::TestCase
  test "reads the operations email at execution and passes no password to the service" do
    calls = []
    with_operations_email("operator@demo.example") do
      with_service(->(**arguments) { calls << arguments }) do
        perform_enqueued_jobs { Platform::ReferenceDemoSeedJob.perform_later }
      end
    end
    assert_equal [ { operations_email: "operator@demo.example" } ], calls
  end

  test "default operations email skips all data and warns once without logging the value" do
    previous_environment = Rails.env
    Rails.env = "production"
    warnings = []
    default_email = Platform::StaffCredentials::DEFAULT_EMAIL
    with_operations_email(default_email) do
      replace(Rails.logger, :warn, ->(message) { warnings << message }) do
        assert_no_difference [ "Platform::User.count", "Platform::Organization.count" ] do
          Platform::ReferenceDemoSeedJob.perform_now
        end
      end
    end
    assert_equal 1, warnings.grep(/\[reference_demo\]/).size
    assert warnings.none? { |message| message.to_s.include?(default_email) }
  ensure
    Rails.env = previous_environment
  end

  test "enqueues a retry when seeding raises" do
    with_service(->(**) { raise "Injected failure" }) do
      assert_enqueued_with(job: Platform::ReferenceDemoSeedJob, args: []) do
        Platform::ReferenceDemoSeedJob.perform_now
      end
    end
  end

  test "simultaneous invocations enter the seed service one at a time" do
    entered = Queue.new
    proceed = Queue.new
    service = ->(**) do
      entered << true
      raise "Test did not release the seed service" unless proceed.pop(timeout: 5)
    end

    with_service(service) do
      first = Thread.new { Platform::ReferenceDemoSeedJob.perform_now }
      assert entered.pop(timeout: 5)
      started = Queue.new
      second = Thread.new do
        started << true
        Platform::ReferenceDemoSeedJob.perform_now
      end
      assert started.pop(timeout: 5)
      assert_nil entered.pop(timeout: 0.1)

      proceed << true
      assert entered.pop(timeout: 5)
    ensure
      2.times { proceed << true }
      first&.value
      second&.value
    end
  end

  private

  def with_operations_email(email, &block)
    replace(Platform::StaffCredentials, :email, -> { email }, &block)
  end

  def with_service(call, &block)
    replace(Platform::ReferenceDemo, :call, call, &block)
  end

  def replace(target, method, implementation)
    original = target.method(method)
    target.define_singleton_method(method, implementation)
    yield
  ensure
    target.define_singleton_method(method, original)
  end
end
