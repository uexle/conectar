require "test_helper"

class FailedTestsReporterTest < ActiveSupport::TestCase
  test "writes failures and errors with a location to rerun, and leaves out passes and skips" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "failed.json")
      reporter = FailedTestsReporter.new(path)

      reporter.record(result("test_passed"))
      reporter.record(result("test_skipped", Minitest::Skip.new))
      reporter.record(result("test_failed", Minitest::Assertion.new))
      reporter.record(result("test_raised", Minitest::UnexpectedError.new(RuntimeError.new("boom"))))
      assert_not File.exist?(path), "the list exists only once the run ends"

      reporter.report

      assert_equal %w[test_failed test_raised].map { |name| { "test" => "Sample##{name}", "location" => "test/sample_test.rb:7" } },
        JSON.parse(File.read(path))
    end
  end

  private
  def result(name, *failures)
    Minitest::Result.new(name).tap do |result|
      result.klass = "Sample"
      result.source_location = [ Rails.root.join("test/sample_test.rb").to_s, 7 ]
      result.failures = failures
    end
  end
end
