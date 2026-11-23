require "test_helper"

class Organizations::AttentionTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "attention")
  end

  teardown do
    destroy_tenant "attention"
    Platform::Organization.where(slug: "attention").delete_all
  end

  test "lists failed publications, failed emails, people who never came in and the plan near its ceiling, in that order" do
    with_tenant do
      project = Organizations::Project.order(:id).first
      project.models.create!(name: "Broken", identifier: "broken").update_columns(publication_status: "error")
      Organizations::MailDelivery.create!(mailer: "UserMailer", to_address: "x@example.com", subject: "Code", status: "failed")
      travel_to(8.days.ago) { Organizations::User.create!(first_name: "Paulo", last_name: "Reis", email: "paulo@example.com", password: "password") }
      (Organizations::Project::PLAN_LIMIT - 1).times { |index| Organizations::Project.create!(name: "Extra #{index}") }
      plan = Organizations::PlanUsage.new("attention")

      items = Organizations::Attention.new(owner, plan:).items

      assert_equal %i[ publication emails never_signed_in plan ], items.map(&:kind)
      assert_equal %i[ danger warning neutral warning ], items.map(&:tone)
      assert_equal "Broken", items.first.subject.name
      assert_equal 1, items.second.count
      assert_equal [ "Paulo Reis" ], items.third.subject.map(&:name)
      assert_equal [ :projects ], items.fourth.subject.map(&:key)
    end
  end

  test "reads each kind only with its permission and leaves out what is not due" do
    with_tenant do
      Organizations::MailDelivery.create!(mailer: "UserMailer", to_address: "x@example.com", subject: "Old", status: "failed", created_at: 2.days.ago)
      Organizations::User.create!(first_name: "New", last_name: "Comer", email: "new@example.com", password: "password")
      Organizations::Project.order(:id).first.models.create!(name: "Broken", identifier: "broken").update_columns(publication_status: "error")
      reader = member("emails", "read")

      assert_empty Organizations::Attention.new(reader, plan: Organizations::PlanUsage.new("attention")).items
      assert_equal [ :publication ], Organizations::Attention.new(owner).items.map(&:kind)
    end
  end

  test "keeps at most four items" do
    with_tenant do
      project = Organizations::Project.order(:id).first
      5.times { |index| project.models.create!(name: "Broken #{index}", identifier: "broken_#{index}").update_columns(publication_status: "error") }

      assert_equal 4, Organizations::Attention.new(owner).items.size
    end
  end

  test "of a project: its failed publications, then its drafts, nothing of the environment, and only with schema there" do
    with_tenant do
      project = Organizations::Project.order(:id).first
      other = Organizations::Project.create!(name: "Other")
      project.models.create!(name: "Broken", identifier: "broken").update_columns(publication_status: "error", updated_at: 1.hour.ago)
      other.models.create!(name: "Far", identifier: "far").update_columns(publication_status: "error")
      project.models.create!(name: "Older", identifier: "older").update_columns(updated_at: 2.days.ago)
      project.models.create!(name: "Returns", identifier: "returns")
      other.models.create!(name: "Elsewhere", identifier: "elsewhere")
      Organizations::MailDelivery.create!(mailer: "UserMailer", to_address: "x@example.com", subject: "Code", status: "failed")

      items = Organizations::Attention.new(owner, project:).items

      assert_equal %i[ publication drafts ], items.map(&:kind)
      assert_equal %i[ danger neutral ], items.map(&:tone)
      assert_equal "Broken", items.first.subject.name
      assert_equal 2, items.second.count
      assert_equal "Returns", items.second.subject.name
      assert_empty Organizations::Attention.new(member("emails", "read"), project:).items
    end
  end

  private
  def with_tenant(&) = Tenancy::Record.with_tenant("attention", &)

  def owner = Organizations::User.find_by!(email: platform_users(:one).email)

  def member(resource, action)
    role = Organizations::Role.create!(name: "#{resource} #{action}")
    role.permissions.create!(project: "*", resource:, action:, scope: "all")
    group = Organizations::Group.create!(name: "#{resource} #{action}")
    group.group_roles.create!(role:)
    Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "#{resource}@example.com", password: "password", skip_default_group: true).tap do |user|
      user.memberships.create!(group:)
    end
  end
end
