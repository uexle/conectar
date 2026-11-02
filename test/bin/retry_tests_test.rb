require "test_helper"
require "open3"

class RetryTestsTest < ActiveSupport::TestCase
  SCRIPT = Rails.root.join("bin/retry-tests").to_s

  # Plays one run per item: nil passes, an array fails with those tests, :crash fails without a list.
  FAKE_RAILS = <<~RUBY
    #!/usr/bin/env ruby
    require "json"
    File.write("calls", ARGV.join(" ") + "\\n", mode: "a")
    step = JSON.parse(File.read("runs.json"))[File.readlines("calls").size - 1]
    exit 0 if step.nil?
    exit 1 if step == "crash"
    File.write(ENV.fetch("FAILED_TESTS_FILE"), JSON.generate(step.map { |name| { test: "T##{'#'}{name}", location: "test/#{'#'}{name}.rb:1" } }))
    exit 1
  RUBY

  setup do
    @dir = Dir.mktmpdir
    FileUtils.mkdir_p(File.join(@dir, "bin"))
    File.write(File.join(@dir, "bin/rails"), FAKE_RAILS, perm: 0o755)
  end

  teardown { FileUtils.rm_rf(@dir) }

  test "a clean run passes without retrying" do
    output, status = retry_tests(nil)

    assert_predicate status, :success?
    assert_equal [ "test:system" ], calls
    assert_no_match "Flaky", output
  end

  test "only what failed runs again, and a test that recovers on the third run passes" do
    output, status = retry_tests(%w[a b], %w[b], nil)

    assert_predicate status, :success?
    assert_equal [ "test:system", "test test/a.rb:1 test/b.rb:1", "test test/b.rb:1" ], calls
    assert_match "::warning title=Flaky test::T#a failed 1 of its runs", output
    assert_match "::warning title=Flaky test::T#b failed 2 of its runs", output
    assert_includes File.read(File.join(@dir, "summary")), "T#b failed 2 of its runs"
  end

  test "a test that fails three runs fails the job and never runs a fourth time" do
    output, status = retry_tests(%w[a b], %w[b], %w[b], nil)

    assert_not_predicate status, :success?
    assert_equal 3, calls.size
    assert_match "failed 3 times:\n  T#b (test/b.rb:1)", output
  end

  test "a run that dies without a list fails at once, on the first run or on a retry" do
    [ [ "crash", nil ], [ %w[a], "crash", nil ] ].each do |runs|
      FileUtils.rm_f(File.join(@dir, "calls"))

      output, status = retry_tests(*runs)

      assert_not_predicate status, :success?
      assert_equal runs.size - 1, calls.size
      assert_match "without a list", output
    end
  end

  private
  def retry_tests(*runs)
    File.write(File.join(@dir, "runs.json"), JSON.generate(runs))
    Open3.capture2e({ "GITHUB_STEP_SUMMARY" => File.join(@dir, "summary") }, SCRIPT, "test:system", chdir: @dir)
  end

  def calls
    File.readlines(File.join(@dir, "calls"), chomp: true)
  end
end
