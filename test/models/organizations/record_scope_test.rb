require "test_helper"

class Organizations::RecordScopeTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("scopeorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Scope Org"
      )
    end
  end

  teardown do
    destroy_tenant "scopeorg"
    Platform::Organization.where(slug: "scopeorg").delete_all
  end

  test "resolves the project the published model and its catalog class" do
    Tenancy::Record.with_tenant("scopeorg") do
      model = publish_notes
      scope = record_scope(owner, "notes")

      assert scope.permitted_project?
      assert_equal project, scope.project
      assert_equal model, scope.schema_model
      assert_equal Organizations::Model::Entry.for(model), scope.entry_class
    end
  end

  test "an unknown project an unknown model and a draft model raise not found" do
    Tenancy::Record.with_tenant("scopeorg") do
      publish_notes
      project.models.create!(name: "Draft", identifier: "drafts")

      assert_raises(ActiveRecord::RecordNotFound) do
        Organizations::RecordScope.new(owner, project_identifier: "nope", model_identifier: "notes")
      end
      assert_raises(ActiveRecord::RecordNotFound) { record_scope(owner, "missing").schema_model }
      assert_raises(ActiveRecord::RecordNotFound) { record_scope(owner, "drafts").schema_model }
    end
  end

  test "flags a project the actor cannot reach without raising or rendering" do
    Tenancy::Record.with_tenant("scopeorg") do
      member = reader(publish_notes)
      hidden = Organizations::Project.create!(name: "Hidden")
      scope = Organizations::RecordScope.new(member, project_identifier: hidden.identifier, model_identifier: "notes")

      assert_equal hidden, scope.project
      assert_not scope.permitted_project?
      assert record_scope(member, "notes").permitted_project?
    end
  end

  test "own scope sees only own rows and all scope sees every row" do
    Tenancy::Record.with_tenant("scopeorg") do
      model = publish_notes(owned: true)
      member = reader(model)
      klass = Organizations::Model::Entry.for(model)
      mine = klass.create!(title: "Mine", owned_by_id: member.id)
      theirs = klass.create!(title: "Theirs", owned_by_id: owner.id)

      member_scope = record_scope(member, "notes")
      owner_scope = record_scope(owner, "notes")

      assert_equal [ mine.id ], member_scope.visible_scope(:read).pluck(:id)
      assert_equal [ mine.id, theirs.id ], owner_scope.visible_scope(:read).order(:id).pluck(:id)
      assert_equal mine, member_scope.visible_record(:read, mine.id)
      assert_equal theirs, owner_scope.visible_record(:read, theirs.id)
      assert_raises(ActiveRecord::RecordNotFound) { member_scope.visible_record(:read, theirs.id) }
      assert_empty member_scope.visible_scope(:update)
    end
  end

  private
  def record_scope(actor, model_identifier)
    Organizations::RecordScope.new(actor, project_identifier: project.identifier, model_identifier:)
  end

  def project
    Organizations::Project.order(:id).first
  end

  def owner
    Organizations::User.order(:id).first
  end

  def publish_notes(owned: false)
    model = project.models.create!(name: "Note", identifier: "notes", owned:)
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def reader(model)
    role = Organizations::Role.create!(name: "Note reader")
    role.permissions.create!(project: project.identifier, resource: model.identifier, action: "read", scope: "own")
    group = Organizations::Group.create!(name: "Note readers")
    group.group_roles.create!(role:)
    user = Organizations::User.create!(
      first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password",
      skip_default_group: true
    )
    user.memberships.create!(group:)
    user
  end
end
