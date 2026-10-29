require "test_helper"

class RecordsPresenceChannelTest < ActionCable::Channel::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  setup { seed_tenant }

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "a reader of the model is present while subscribed, and the others hear each arrival and departure" do
    in_tenant do
      notes = publish_notes
      user = reader(notes)
      stream = Organizations::Model.stream_name(notes.id, :presence)
      stub_connection current_user: user, current_tenant: "modelorg"

      assert_broadcasts(stream, 1) { subscribe model: notes.id }
      assert subscription.confirmed?
      assert_has_stream stream
      assert_equal [ user.id ], Organizations::Presence.live.where(model: notes).pluck(:organizations_user_id)

      assert_broadcasts(stream, 1) { unsubscribe }
      assert_empty Organizations::Presence.where(model: notes)
    end
  end

  test "the heartbeat keeps the row alive and brings back one that expired" do
    in_tenant do
      notes = publish_notes
      stub_connection current_user: reader(notes), current_tenant: "modelorg"
      subscribe model: notes.id
      presence = Organizations::Presence.sole

      travel 60.seconds do
        perform :appear
        assert_equal Time.current.to_i, presence.reload.seen_at.to_i
      end

      presence.delete
      assert_broadcasts(Organizations::Model.stream_name(notes.id, :presence), 1) { perform :appear }
      assert_equal 1, Organizations::Presence.live.where(model: notes).count
    end
  end

  test "subscribing to a model without read on it, or to none, is rejected and records nothing" do
    in_tenant do
      notes = publish_notes
      tasks = publish_named("Task", "tasks")
      stub_connection current_user: reader(notes), current_tenant: "modelorg"

      subscribe model: tasks.id
      assert subscription.rejected?

      subscribe model: 0
      assert subscription.rejected?
      assert_empty Organizations::Presence.all
    end
  end

  private
  def in_tenant(&) = Tenancy::Record.with_tenant("modelorg", &)
end
