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
end
