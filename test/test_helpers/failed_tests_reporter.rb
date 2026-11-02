require "json"

# Writes the tests that failed to FAILED_TESTS_FILE, for bin/retry-tests. Only at the end of the run:
# a run that dies midway leaves no file, and the script reads that as a failure it cannot retry.
class FailedTestsReporter < Minitest::AbstractReporter
  def self.minitest_plugin_init(_options)
    Minitest.reporter << new(ENV["FAILED_TESTS_FILE"]) if ENV["FAILED_TESTS_FILE"]
  end

  def initialize(path)
    super()
    @path = path
    @failed = []
  end

  def record(result)
    return if result.passed? || result.skipped?

    file, line = result.source_location
    @failed << { test: "#{result.klass}##{result.name}", location: "#{relative(file)}:#{line}" }
  end

  def report
    File.write(@path, JSON.generate(@failed))
  end

  private
  def relative(file)
    Pathname(file).relative_path_from(Dir.pwd).to_s
  end
end

Minitest.register_plugin FailedTestsReporter
