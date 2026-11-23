require "test_helper"
require "turbo/broadcastable/test_helper"

class Platform::OrganizationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper

  test "register creates a requested organization and enqueues provision" do
    organization = nil

    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      organization = Platform::Organization.register(
        platform_user: platform_users(:one),
        name: "Acme",
        slug: "acme"
      )
    end

    assert organization.persisted?
    assert organization.requested?
    assert_equal "test", organization.plan
    assert_equal platform_users(:one), organization.created_by
  end

  test "normalizes slug and name" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: " Acme ",
      slug: " ACME "
    )

    assert_equal "acme", organization.slug
    assert_equal "Acme", organization.name
  end

  test "rejects a reserved slug" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Admin",
      slug: "admin"
    )

    assert_not organization.persisted?
    assert organization.errors.of_kind?(:slug, :reserved)
  end

  test "rejects a short or invalid slug" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "ac"
    )

    assert_not organization.persisted?
    assert organization.errors.of_kind?(:slug, :invalid)
  end

  test "rejects a duplicate slug" do
    Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization = Platform::Organization.register(
      platform_user: platform_users(:two),
      name: "Acme Two",
      slug: "acme"
    )

    assert_not organization.persisted?
    assert organization.errors.of_kind?(:slug, :taken)
  end

  test "rejects a second organization for the same platform user" do
    first = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Beta",
      slug: "beta"
    )

    assert_equal first, organization
    assert_equal "acme", organization.slug
    assert_equal 1, Platform::Organization.where(created_by: platform_users(:one)).count
  end

  test "cancel marks a requested organization as canceling without enqueueing" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )

    assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
      assert organization.cancel
    end

    assert organization.canceling?
  end

  test "cannot cancel after processing starts" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "processing")

    assert_not organization.cancel
    assert organization.processing?
  end

  test "retry is allowed one hour after cancel or error" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "canceled", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)

    assert_not organization.retry_allowed?
    travel Platform::Organization::RETRY_AFTER + 1.second

    assert organization.retry_allowed?
  end

  test "retry requeues provision on the same organization" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "error", provisioning_phase: "project", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    travel Platform::Organization::RETRY_AFTER + 1.second

    retried = nil
    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      retried = Platform::Organization.register(
        platform_user: platform_users(:one),
        name: "Acme West",
        slug: "acmewest"
      )
    end

    assert_equal organization, retried
    assert retried.requested?
    assert_equal "acmewest", retried.slug
    assert_nil retried.retry_available_at
    assert_nil retried.reload.read_attribute(:provisioning_phase)
    assert_equal "queued", retried.provisioning_phase
  end

  test "retry does not reset a standard plan" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(plan: "standard", status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    travel Platform::Organization::RETRY_AFTER + 1.second

    retried = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme West",
      slug: "acmewest"
    )

    assert_equal organization, retried
    assert_equal "standard", retried.plan
  end

  test "rejects the retired free plan value" do
    organization = Platform::Organization.new(
      name: "Acme",
      slug: "acme",
      created_by: platform_users(:one),
      plan: "free",
      status: "requested"
    )

    assert_not organization.valid?
    assert organization.errors.of_kind?(:plan, :inclusion)
  end

  test "limited_for? is true without a row and false on standard" do
    assert Platform::Organization.limited_for?(nil)
    assert Platform::Organization.limited_for?("missing")

    Platform::Organization.create!(
      name: "Acme",
      slug: "acme",
      created_by: platform_users(:one),
      plan: "standard",
      status: "success"
    )

    assert_not Platform::Organization.limited_for?("acme")
    assert Platform::Organization.limited_for?("other")
  end

  test "retry keeps the previous organization when the slug is reserved" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    travel Platform::Organization::RETRY_AFTER + 1.second

    retried = nil
    assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
      retried = Platform::Organization.register(
        platform_user: platform_users(:one),
        name: "Admin",
        slug: "admin"
      )
    end

    assert_equal organization, retried
    assert retried.errored?
    assert retried.errors.of_kind?(:slug, :reserved)
    assert_equal "acme", retried.reload.slug
  end

  test "the provisioning phase follows the status, and the recorded step while processing or where an error stopped" do
    assert_equal %w[ queued received database structure project ready ], Platform::Organization::PROVISIONING_PHASES
    organization = register

    assert_equal "queued", organization.provisioning_phase
    organization.update!(status: "canceling")
    assert_equal "queued", organization.provisioning_phase
    organization.update!(status: "canceled", provisioning_phase: "structure")
    assert_equal "queued", organization.provisioning_phase

    organization.update!(status: "processing", provisioning_phase: nil)
    assert_equal "received", organization.provisioning_phase
    organization.update!(provisioning_phase: "database")
    assert_equal "database", organization.provisioning_phase
    organization.update!(provisioning_phase: "structure")
    assert_equal "structure", organization.provisioning_phase

    organization.update!(status: "error")
    assert_equal "structure", organization.provisioning_phase

    organization.update!(status: "success", provisioning_phase: "project")
    assert_equal "ready", organization.provisioning_phase
  end

  test "each phase has a label in English and Portuguese" do
    organization = register
    english = [ "Request sent", "Request received", "Environment database", "Initial structure", "First project, Owners and Members", "Ready to sign in" ]
    portuguese = [ "Pedido enviado", "Pedido recebido", "Banco de dados do ambiente", "Estrutura inicial", "Primeiro projeto, Donos e Membros", "Pronto para entrar" ]

    I18n.with_locale(:en) do
      assert_equal english, Platform::Organization::PROVISIONING_PHASES.map { |phase| organization.provisioning_phase_label(phase) }
      assert_equal "Request sent", organization.provisioning_phase_label
    end
    I18n.with_locale(:"pt-BR") do
      assert_equal portuguese, Platform::Organization::PROVISIONING_PHASES.map { |phase| organization.provisioning_phase_label(phase) }
      assert_equal "Pedido enviado", organization.provisioning_phase_label
    end
  end

  test "recording the phase is not audited, while each status change still is" do
    organization = register
    events = -> { Platform::AuditEvent.where(auditable_type: organization.class.name, auditable_id: organization.id) }

    assert_no_difference(-> { events.call.count }) { organization.update!(provisioning_phase: "database") }
    assert_difference(-> { events.call.where(action: "organization.status_changed").count }, 1) do
      organization.update!(status: "processing")
    end
    assert_difference(-> { events.call.where(action: "organization.status_changed").count }, 1) do
      organization.update!(status: "error", provisioning_phase: "project", retry_available_at: 1.hour.from_now)
    end
  end

  test "becoming ready records when, once, and the welcome ends after a few views or days" do
    organization = register
    assert_nil organization.ready_at
    assert_not organization.welcoming?

    freeze_time do
      organization.update!(status: "success")
      assert_equal Time.current, organization.ready_at
    end
    assert organization.welcoming?

    ready_at = organization.ready_at
    travel_to 1.day.from_now do
      organization.update!(plan: "standard")
      organization.update!(plan: "test")
    end
    assert_equal ready_at, organization.reload.ready_at

    Platform::Organization::WELCOME_VIEWS.times { organization.count_welcome_view }
    assert_not organization.reload.welcoming?

    organization.update_columns(welcome_views: 0)
    assert organization.reload.welcoming?
    travel_to((Platform::Organization::WELCOME_DAYS + 1).days.from_now) { assert_not organization.welcoming? }
  end

  test "counting a welcome view is neither audited nor broadcast" do
    organization = register
    organization.update_columns(status: "success", ready_at: Time.current)
    events = -> { Platform::AuditEvent.where(auditable_type: organization.class.name, auditable_id: organization.id).count }

    assert_no_difference(events) do
      assert_no_turbo_stream_broadcasts(organization) { organization.count_welcome_view }
    end
  end

  test "a commit that changes the status, the phase or the retry wait refreshes the organization's stream" do
    organization = register
    stream = [ organization, :provisioning ]

    assert_broadcasts_refresh(stream) { assert organization.cancel }
    assert_broadcasts_refresh(stream) { organization.update!(status: "processing") }
    %w[ database structure project ].each do |phase|
      assert_broadcasts_refresh(stream) { organization.update!(provisioning_phase: phase) }
    end
    assert_broadcasts_refresh(stream) { organization.update!(status: "success") }
    assert_broadcasts_refresh(stream) { organization.update!(status: "canceled", retry_available_at: 1.hour.from_now) }
    assert_broadcasts_refresh(stream) { organization.update!(status: "error") }
    assert_broadcasts_refresh(stream) { organization.update!(retry_available_at: 1.minute.ago) }

    quiet = capture_turbo_stream_broadcasts(stream) do
      perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob) { organization.update!(name: "Acme West", slug: "acmewest", plan: "standard") }
    end
    assert_empty quiet

    assert_broadcasts_refresh(stream) do
      Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
    end
  end

  test "new organizations and phase changes broadcast only refreshes to the staff stream" do
    organization = nil
    assert_broadcasts_refresh(:staff_provisioning) { organization = register }
    own_jobs = performed_jobs.select { |job| job[:job] == Turbo::Streams::BroadcastStreamJob && job[:args].first == "#{organization.to_gid_param}:provisioning" }
    assert_empty own_jobs
    assert_broadcasts_refresh(:staff_provisioning) { organization.update!(status: "processing", provisioning_phase: "database") }
    assert_broadcasts_refresh(:staff_provisioning) { organization.update!(status: "error") }
  end

  test "an error or a cancel with a retry wait schedules its release for the end of the wait" do
    organization = register
    retry_at = Platform::Organization::RETRY_AFTER.from_now.change(usec: 0)

    assert_enqueued_with(job: Platform::ReleaseRetryJob, args: [ organization ], at: retry_at) do
      organization.update!(status: "error", retry_available_at: retry_at)
    end
    assert_enqueued_with(job: Platform::ReleaseRetryJob, at: retry_at + 1.minute) do
      organization.update!(status: "canceled", retry_available_at: retry_at + 1.minute)
    end
    assert_no_enqueued_jobs(only: Platform::ReleaseRetryJob) do
      organization.update!(status: "error")
      organization.update!(status: "success", retry_available_at: nil)
    end
  end

  private
  def register
    Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
  end

  def assert_broadcasts_refresh(stream, &block)
    broadcasts = capture_turbo_stream_broadcasts(stream) do
      perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob, &block)
    end
    assert_equal [ "refresh" ], broadcasts.map { |broadcast| broadcast["action"] }
  end
end
