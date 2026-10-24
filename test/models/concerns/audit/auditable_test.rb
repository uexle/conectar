require "test_helper"

class Audit::AuditableTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @staff = platform_users(:staff)
    Current.session = @staff.sessions.create!
    Current.source = "web"
    Platform::AuditEvent.delete_all
  end

  teardown { Current.reset }

  test "create, update and destroy of a user become events with the actor and a filtered diff" do
    user = Platform::User.create!(first_name: "Ana", last_name: "Silva", email: "ana@example.com", password: "password", password_confirmation: "password")
    created = Platform::AuditEvent.find_by!(action: "user.created")
    assert_equal user.id, created.auditable_id
    assert_equal "Ana Silva (ana@example.com)", created.auditable_label
    assert_equal "Staff Admin (staff@example.com)", created.actor_label
    assert_equal "[FILTERED]", created.diff["password_digest"]
    assert_equal [ nil, "ana@example.com" ], created.diff["email"]
    assert_not created.diff.key?("created_at")

    user.update!(first_name: "Anna")
    updated = Platform::AuditEvent.find_by!(action: "user.updated")
    assert_equal({ "first_name" => [ "Ana", "Anna" ] }, updated.diff)

    user.destroy!
    destroyed = Platform::AuditEvent.find_by!(action: "user.destroyed")
    assert_equal "Anna Silva (ana@example.com)", destroyed.auditable_label
    assert_equal "[FILTERED]", destroyed.diff["password_digest"]
  end

  test "a save that changes nothing leaves no event" do
    user = platform_users(:one)

    user.save!
    user.touch

    assert_empty Platform::AuditEvent.all
  end

  test "roles and groups are audited like users" do
    role = Platform::Role.create!(name: "Auditor")
    group = Platform::Group.create!(name: "Night shift")
    role.update!(name: "Chief auditor")
    group.update!(name: "Day shift")

    assert_equal %w[ group.created group.updated role.created role.updated ], Platform::AuditEvent.order(:action).pluck(:action).uniq
    assert_equal({ "name" => [ "Auditor", "Chief auditor" ] }, Platform::AuditEvent.find_by!(action: "role.updated").diff)
  end

  test "organization events carry the organization and name the transition" do
    organization = Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
    created = Platform::AuditEvent.find_by!(action: "organization.created")
    assert_equal organization.id, created.organization_id
    assert_equal "Acme (acme)", created.auditable_label

    organization.update!(status: "processing")
    organization.update!(plan: "standard")
    organization.update!(name: "Acme Ltd")
    organization.update!(retry_available_at: 1.hour.from_now)

    assert_equal %w[ organization.created organization.status_changed organization.plan_changed organization.updated ],
      Platform::AuditEvent.where(organization_id: organization.id).order(:id).pluck(:action)
    assert_equal({ "status" => [ "requested", "processing" ] }, Platform::AuditEvent.find_by!(action: "organization.status_changed").diff)
  end

  test "replace_permissions! is one event with the added and removed permissions" do
    role = Platform::Role.create!(name: "Auditor")
    Platform::AuditEvent.delete_all

    assert role.replace_permissions!([ { resource: "emails", action: "read" }, { resource: "roles", action: "read" } ], actor: @staff)
    assert role.replace_permissions!([ { resource: "emails", action: "read" }, { resource: "groups", action: "read" } ], actor: @staff)

    events = Platform::AuditEvent.order(:id)
    assert_equal %w[ role.permissions_replaced ] * 2, events.pluck(:action)
    assert_equal({ "added" => [ "emails:read", "roles:read" ] }, events.first.diff)
    assert_equal({ "added" => [ "groups:read" ], "removed" => [ "roles:read" ] }, events.last.diff)
    assert_equal "Staff Admin (staff@example.com)", events.last.actor_label
  end

  test "replace_permissions! leaves no event when nothing changes or when it is refused" do
    role = Platform::Role.create!(name: "Auditor")
    role.replace_permissions!([ { resource: "emails", action: "read" } ], actor: @staff)
    Platform::AuditEvent.delete_all

    assert role.replace_permissions!([ { resource: "emails", action: "read" } ], actor: @staff)
    assert_not role.replace_permissions!([ { resource: "emails", action: "read" }, { resource: "billing", action: "manage" } ], actor: platform_users(:two))
    assert_not role.replace_permissions!([ { resource: "nonsense", action: "read" } ], actor: @staff)

    assert_empty Platform::AuditEvent.all
  end

  test "replace_members! and replace_roles! are one event each, with readable names" do
    group = Platform::Group.create!(name: "Night shift")
    ana = platform_users(:one)
    bob = platform_users(:two)
    Platform::AuditEvent.delete_all

    assert group.replace_members!([ ana.id, bob.id ], actor: @staff)
    assert group.replace_members!([ bob.id ], actor: @staff)
    role = Platform::Role.find_by!(identifier: "member")
    assert group.replace_roles!([ role.id ], actor: @staff)

    members = Platform::AuditEvent.where(action: "group.members_changed").order(:id)
    assert_equal({ "added" => [ ana.audit_label, bob.audit_label ] }, members.first.diff)
    assert_equal({ "removed" => [ ana.audit_label ] }, members.last.diff)
    assert_equal({ "added" => [ role.name ] }, Platform::AuditEvent.find_by!(action: "group.roles_changed").diff)
    assert_equal 3, Platform::AuditEvent.count, "membership and group role rows have no event of their own"
  end

  # Uma segunda trilha, com catálogo e ator próprios: o concern não depende da do plano de controle.
  # Mesma tabela e mesmo model, só a configuração de `audited` muda por subclasse.
  class SandboxTrail < ApplicationRecord
    self.table_name = "platform_audit_events"
    include Audit::Trail

    audit_catalog "only_group" => %w[ created updated ], "except_group" => %w[ created updated ], "both_group" => %w[ created ],
                  "typo_group" => %w[ created ], "free_group" => %w[ created updated ]

    def self.current_actor = Current.platform_user
  end

  class OnlyGroup < Platform::Group
    audited trail: SandboxTrail, only: %w[ name ]
  end

  class ExceptGroup < Platform::Group
    audited trail: SandboxTrail, except: %w[ name ]
  end

  class BothGroup < Platform::Group
    audited trail: SandboxTrail, only: %w[ name restricted ], except: %w[ restricted ]
  end

  class TypoGroup < Platform::Group
    audited trail: SandboxTrail, only: %w[ nmae ]
  end

  class FreeGroup < Platform::Group
    audited trail: SandboxTrail
  end

  test "a model is audited into the trail it names, with that trail's actor" do
    FreeGroup.create!(name: "Night shift")

    assert_equal [ "free_group.created" ], SandboxTrail.pluck(:action)
    assert_equal "Staff Admin (staff@example.com)", SandboxTrail.first.actor_label
    assert_instance_of SandboxTrail, SandboxTrail.first
  end

  test "an action outside the catalog of the trail does not write, so a new model must register its category" do
    assert_raises(ActiveRecord::RecordInvalid) { Audit::Recorder.record(trail: SandboxTrail, action: "unregistered.created") }
  end

  test "every audited model of the app has its category and the actions the concern writes in its trail's catalog" do
    Rails.application.eager_load!
    models = ActiveRecord::Base.descendants.select { |model| model.try(:audit_trail) && app_model?(model) }

    assert_includes models, Platform::Setting
    assert_includes models, Organizations::Setting
    assert_empty catalog_gaps(models)
  end

  test "the catalog check names a model whose trail misses an action the concern writes" do
    assert_equal [ "#{OnlyGroup.name}: only_group.destroyed in #{SandboxTrail.name}" ], catalog_gaps([ OnlyGroup ])
  end

  test "a trail without a current actor says so" do
    bare = Class.new(ApplicationRecord) { self.table_name = "platform_audit_events" }
    bare.include(Audit::Trail)

    assert_raises(NotImplementedError) { bare.current_actor }
  end

  test "only audits the listed fields and ignores updates that touch none" do
    group = OnlyGroup.create!(name: "Night shift")
    assert_equal [ "name" ], SandboxTrail.find_by!(action: "only_group.created").diff.keys

    group.update!(name: "Day shift")
    assert_equal({ "name" => [ "Night shift", "Day shift" ] }, SandboxTrail.find_by!(action: "only_group.updated").diff)

    SandboxTrail.delete_all
    group.update!(restricted: true)
    assert_empty SandboxTrail.all, "a field outside `only` never becomes an event"
  end

  test "except audits everything but the listed fields" do
    group = ExceptGroup.create!(name: "Night shift")
    diff = SandboxTrail.find_by!(action: "except_group.created").diff
    assert_not diff.key?("name")
    assert_includes diff.keys, "identifier"

    SandboxTrail.delete_all
    group.update!(name: "Day shift")
    assert_empty SandboxTrail.all, "an update that only touches an excluded field leaves no event"
  end

  test "only and except together: only first, then except" do
    BothGroup.create!(name: "Night shift")

    assert_equal [ "name" ], SandboxTrail.find_by!(action: "both_group.created").diff.keys
  end

  test "a misspelled field fails at the first use instead of auditing nothing" do
    error = assert_raises(ArgumentError) { TypoGroup.create!(name: "Night shift") }

    assert_match(/nmae/, error.message)
    assert_empty SandboxTrail.all
  end

  test "an audit that cannot be written undoes the change" do
    role = Platform::Role.create!(name: "Auditor")
    Platform::AuditEvent.singleton_class.define_method(:create!) { |*| raise "disk full" }

    assert_raises(RuntimeError) { role.update!(name: "Renamed") }
    assert_equal "Auditor", role.reload.name

    assert_raises(RuntimeError) { role.replace_permissions!([ { resource: "emails", action: "read" } ], actor: @staff) }
    assert_empty role.permissions.reload
  ensure
    Platform::AuditEvent.singleton_class.remove_method(:create!)
  end

  private
  # The actions a trail accepts are the ones its write validates against, so this checks the real gate.
  def catalog_gaps(models)
    models.flat_map do |model|
      accepted = model.audit_trail.validators_on(:action).grep(ActiveModel::Validations::InclusionValidator).flat_map { |validator| validator.options[:in] }
      %w[ created updated destroyed ].map { |name| "#{model.name.demodulize.underscore}.#{name}" }
        .reject { |action| accepted.include?(action) }
        .map { |action| "#{model.name}: #{action} in #{model.audit_trail.name}" }
    end
  end

  def app_model?(model)
    Object.const_source_location(model.name)&.first.to_s.start_with?(Rails.root.join("app/models").to_s)
  end
end
