require "test_helper"

class Organizations::FirstStepsTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "firststeps")
  end

  teardown do
    destroy_tenant "firststeps"
    Platform::Organization.where(slug: "firststeps").delete_all
  end

  test "each step marks itself from the real state and the first one not done is current" do
    Tenancy::Record.with_tenant("firststeps") do
      steps = Organizations::FirstSteps.new
      assert_equal [ false ] * 5, steps.steps.map(&:done)
      assert_equal :table, steps.current.key

      model = Organizations::Project.order(:id).first.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      steps = Organizations::FirstSteps.new
      assert_equal :publish, steps.current.key
      assert_equal 1, steps.done_count

      assert model.publish_later
      model.apply_publication!
      Organizations::AuditEvent.create!(action: "record.created", auditable_type: "Note", auditable_id: 1, model_id: model.id, project_id: model.project_id)
      Organizations::User.create!(first_name: "Second", last_name: "Person", email: "second@example.com", password: "password")
      assert_equal :token, Organizations::FirstSteps.new.current.key

      Organizations::AuditEvent.create!(action: "token.issued", actor_label: "One User")
      steps = Organizations::FirstSteps.new
      assert steps.complete?
      assert_nil steps.current
    end
  end

  test "the steps of a project are its first three, read in that project only" do
    Tenancy::Record.with_tenant("firststeps") do
      project = Organizations::Project.order(:id).first
      other = Organizations::Project.create!(name: "Other")
      steps = Organizations::FirstSteps.new(project:)
      assert_equal %i[ table publish records ], steps.steps.map(&:key)
      assert_equal [ false ] * 3, steps.steps.map(&:done)

      model = other.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      Organizations::AuditEvent.create!(action: "record.created", auditable_type: "Note", auditable_id: 1, model_id: model.id, project_id: other.id)
      assert Organizations::FirstSteps.new(project: other).complete?
      assert_equal 0, Organizations::FirstSteps.new(project:).done_count
      assert_equal :person, Organizations::FirstSteps.new.current.key

      project.models.create!(name: "Here", identifier: "here")
      steps = Organizations::FirstSteps.new(project:)
      assert_equal [ true, false, false ], steps.steps.map(&:done)
      assert_equal :publish, steps.current.key
    end
  end
end
