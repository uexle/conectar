require "test_helper"

class RecordHistoryHelperTest < ActionView::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  Event = Struct.new(:actor_type, :actor_id, :diff, keyword_init: true)

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "people of a page by id in one query: actors and owners in the diff, removed ones missing" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      ana, bruno = %w[ Ana Bruno ].map do |name|
        Organizations::User.create!(first_name: name, last_name: "Lima", email: "#{name.downcase}@example.com", password: "password", skip_default_group: true)
      end
      events = [
        Event.new(actor_type: "Organizations::User", actor_id: ana.id, diff: { "changed" => [ "title" ] }),
        Event.new(actor_type: "Organizations::User", actor_id: ana.id, diff: { "values" => { "owned_by" => [ bruno.id, 999_999 ] } }),
        Event.new(actor_type: nil, actor_id: nil, diff: nil),
        Event.new(actor_type: "Organizations::ApiToken", actor_id: 424_242, diff: {})
      ]

      people = assert_queries_count(1) { record_history_people(events) }
      assert_equal({ ana.id => "Ana Lima", bruno.id => "Bruno Lima" }, people)
      assert_no_queries { assert_equal({}, record_history_people(events.last(2))) }
    end
  end
end
