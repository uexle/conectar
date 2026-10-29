require "test_helper"

class Organizations::PresenceTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "colleagues are the others live in the model who share a group with the viewer, once each" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      tasks = publish_named("Task", "tasks")
      team = Organizations::Group.create!(name: "Team")
      viewer = person("Vera", team)
      ana = person("Ana", team)
      bia = person("Bia", team)
      stranger = person("Caio", Organizations::Group.create!(name: "Elsewhere"))
      gone = person("Duda", team)
      elsewhere = person("Edu", team)

      [ viewer, ana, ana, bia, stranger ].each { |user| here(user, notes) }
      here(gone, notes, seen_at: (Organizations::Presence::TTL + 1.second).ago)
      here(elsewhere, tasks)

      assert_equal [ ana, bia ], Organizations::Presence.colleagues_of(viewer, notes).to_a
      assert_empty Organizations::Presence.colleagues_of(stranger, notes)
    end
  end

  private
  def person(first_name, group)
    Organizations::User.create!(first_name:, last_name: "Silva", email: "#{first_name.downcase}@example.com", password: "password",
      skip_default_group: true).tap { |user| user.memberships.create!(group:) }
  end

  def here(user, model, seen_at: Time.current)
    Organizations::Presence.create!(organizations_user: user, model:, token: SecureRandom.uuid, seen_at:)
  end
end
