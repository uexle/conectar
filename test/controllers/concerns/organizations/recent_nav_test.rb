require "test_helper"

# The cookie side of Continue: how `recent_nav` is read and written. What each entry becomes, and
# who may see it, is in the home's controller test.
class Organizations::RecentNavTest < ActiveSupport::TestCase
  class Host
    include Organizations::RecentNav

    attr_reader :cookies

    def initialize(cookies) = @cookies = cookies
  end

  Record = Struct.new(:id)
  Model = Struct.new(:id)

  setup do
    @request = ActionDispatch::TestRequest.create
    @host = Host.new(@request.cookie_jar)
  end

  test "reads the current format, newest first, with the time of each entry" do
    @request.cookie_jar[:recent_nav] = [ [ "record:3:7", 1_700_000_100 ], [ "users", 1_700_000_000 ] ].to_json

    assert_equal [ [ "record:3:7", 1_700_000_100 ], [ "users", 1_700_000_000 ] ], @host.send(:recent_nav_entries)
  end

  test "still reads the first format, keys without time" do
    @request.cookie_jar[:recent_nav] = %w[ users model_notes ].to_json

    assert_equal [ [ "users", nil ], [ "model_notes", nil ] ], @host.send(:recent_nav_entries)
  end

  test "drops a cookie it cannot read and keeps at most six distinct entries" do
    @request.cookie_jar[:recent_nav] = "not json"
    assert_equal [], Host.new(@request.cookie_jar).send(:recent_nav_entries)

    @request.cookie_jar[:recent_nav] = (%w[ a a ] + %w[ b c d e f g h ]).map { |key| [ key, 1 ] }.push([ 42, 1 ]).to_json
    assert_equal %w[ a b c d e f ], Host.new(@request.cookie_jar).send(:recent_nav_entries).map(&:first)
  end

  test "remembering a record puts it first, once, and keeps the limit" do
    @request.cookie_jar[:recent_nav] = (1..6).map { |index| [ "record:3:#{index}", index ] }.to_json

    travel_to Time.zone.at(1_800_000_000) do
      @host.send(:remember_recent_record, Model.new(3), Record.new(4))
    end

    entries = JSON.parse(@request.cookie_jar[:recent_nav])
    assert_equal [ "record:3:4", 1_800_000_000 ], entries.first
    assert_equal %w[ record:3:4 record:3:1 record:3:2 record:3:3 record:3:5 record:3:6 ], entries.map(&:first)
  end
end
