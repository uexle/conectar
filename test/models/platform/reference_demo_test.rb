require "test_helper"

class Platform::ReferenceDemoTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  self.use_transactional_tests = false

  OPERATIONS_EMAIL = "operator@demo.example"
  TEST_PASSWORD = "reference-demo-test-password"
  TICKET = "chamado_ab12cd"
  CATEGORY = "categoria_cd34ef"
  TECHNICIAN = "responsavel_ef56ab"
  COMMENT = "comentario_bc78de"
  JUNCTION = "chamado_responsavel_de90ab"
  SOFIA = "sofia@empresaa.example"
  TIAGO = "tiago@empresaa.example"

  teardown do
    destroy_tenant "empresaa", "empresab"
    ActiveStorage::Blob.find_each { |blob| blob.service.delete(blob.key) }
  end

  test "creates the reference dataset and keeps the same rows, files and passwords on replay" do
    staff = Platform::User.create!(
      email: OPERATIONS_EMAIL, first_name: "Demo", last_name: "Staff",
      password: TEST_PASSWORD, skip_default_group: true
    )
    Platform::Membership.grant_restricted!(platform_user: staff, group: platform_groups(:admins))
    staff_digest = staff.password_digest

    assert_no_enqueued_jobs(only: MailDeliveryJob) do
      assert_no_difference "ActionMailer::Base.deliveries.size" do
        seed
        snapshot = demo_snapshot
        seed
        assert_equal snapshot, demo_snapshot
      end
    end
    assert staff.reload.admin?
    assert staff.password_digest == staff_digest

    expected_owners = { "empresaa" => "ana@empresaa.example", "empresab" => "bruno@empresab.example" }
    expected_owners.each do |slug, email|
      organization = Platform::Organization.find_by!(slug:)
      assert organization.success?
      assert_equal email, organization.created_by.email
      assert organization.created_by.email_verified?
      assert organization.created_by.authenticate(TEST_PASSWORD)

      Tenancy::Record.with_tenant(slug) do
        owner = Organizations::User.find_by!(email:)
        operator = Organizations::User.find_by!(email: OPERATIONS_EMAIL)
        assert owner.authenticate(TEST_PASSWORD)
        assert owner.email_verified?
        assert_equal [ "owners" ], owner.groups.pluck(:identifier)
        assert_equal [ "owners" ], operator.groups.pluck(:identifier)
        assert operator.email_verified?
        assert_not operator.password_set?
        assert operator.allow?(:api, :read)
        assert operator.allow?(:schema, :manage, project: Organizations::Project.sole.identifier, scope: :all)
      end
    end

    Tenancy::Record.with_tenant("empresab") do
      assert_equal "Empresa B", Organizations::Project.sole.name
      assert_empty Organizations::Model.all
      assert_equal expected_owners.fetch("empresab"), Organizations::User.where.not(email: OPERATIONS_EMAIL).sole.email
    end

    Tenancy::Record.with_tenant("empresaa") do
      project = Organizations::Project.sole
      assert_equal "Suporte", project.name
      assert_equal 1, project.id
      assert_equal [ CATEGORY, TECHNICIAN, TICKET, COMMENT, JUNCTION ].sort, project.models.pluck(:identifier).sort
      assert project.models.all?(&:publication_published?)
      assert_equal [ "Acesso e senha", "Erro no sistema", "Equipamento" ], rows(CATEGORY).order(:id).pluck(:nome)
      assert_equal 2, rows(TECHNICIAN).count
      assert_equal 4, rows(TICKET).count
      assert_equal 3, rows(COMMENT).count
      assert_equal %w[ apoio principal principal ], rows(JUNCTION).order(:papel_no_atendimento).pluck(:papel_no_atendimento)
      assert Organizations::Model.find_by!(identifier: JUNCTION).junction?

      users = Organizations::User.all.index_by(&:email)
      [ [ SOFIA, "Solicitantes" ], [ TIAGO, "Técnicos" ] ].each do |email, group|
        assert users.fetch(email).authenticate(TEST_PASSWORD)
        assert users.fetch(email).email_verified?
        assert_includes users.fetch(email).groups.pluck(:name), group
      end

      owners = rows(TICKET).group(:owned_by_id).count
      assert_equal({ users.fetch(expected_owners.fetch("empresaa")).id => 1, users.fetch(SOFIA).id => 2, users.fetch(TIAGO).id => 1 }, owners)
      attachments = rows(TICKET).all.select { |record| record.captura_do_erro.attached? }
      assert_equal [ users.fetch(expected_owners.fetch("empresaa")).id, users.fetch(SOFIA).id ].sort, attachments.map(&:owned_by_id).sort
      attachments.each do |record|
        blob = record.captura_do_erro.blob
        assert_equal "image/png", blob.content_type
        assert_operator blob.byte_size, :<=, 100.kilobytes
        assert blob.download.start_with?("\x89PNG\r\n\x1a\n".b)
      end

      assert_ticket_schema
      assert_role_permissions(project)
    end
  end

  test "four different random passwords are kept even when the job runs again" do
    credentials = Platform::StaffCredentials
    original = credentials.method(:email)
    credentials.define_singleton_method(:email) { OPERATIONS_EMAIL }

    run_product_jobs { Platform::ReferenceDemoSeedJob.perform_now }
    first_run = fixture_passwords
    run_product_jobs { Platform::ReferenceDemoSeedJob.perform_now }

    assert_equal 4, first_run.size
    assert first_run.all?(&:present?) && first_run.uniq.size == 4
    assert first_run == fixture_passwords
  ensure
    credentials.define_singleton_method(:email, original)
  end

  test "resumes after an interrupted attachment and preserves the already seeded rows" do
    interrupted = Class.new(Platform::ReferenceDemo) do
      def attach_screenshot(ticket, actor)
        raise "Injected failure" if actor.email == Platform::ReferenceDemoTest::SOFIA

        super
      end
    end

    run_product_jobs do
      error = assert_raises(RuntimeError) do
        interrupted.call(operations_email: OPERATIONS_EMAIL, password: TEST_PASSWORD)
      end
      assert_equal "Injected failure", error.message
    end

    ticket_ids, blob_id = Tenancy::Record.with_tenant("empresaa") do
      tickets = rows(TICKET).order(:id)
      assert_equal 4, tickets.count
      assert_empty rows(COMMENT).all
      [ tickets.ids, tickets.first.captura_do_erro.blob.id ]
    end
    seed

    Tenancy::Record.with_tenant("empresaa") do
      tickets = rows(TICKET).order(:id)
      assert_equal ticket_ids, tickets.ids
      assert_equal blob_id, tickets.first.captura_do_erro.blob.id
      assert_equal 2, tickets.count { |ticket| ticket.captura_do_erro.attached? }
      assert_equal 3, rows(COMMENT).count
    end
  end

  test "waits for the first tenant before requesting the second and reuses the queued publication" do
    assert_enqueued_jobs 1, only: Platform::ProvisionTenantJob do
      assert_raises(Platform::ReferenceDemo::ProductJobPending) do
        Platform::ReferenceDemo.call(operations_email: OPERATIONS_EMAIL, password: TEST_PASSWORD)
      end
    end
    assert Platform::Organization.find_by!(slug: "empresaa").requested?
    assert_not Platform::Organization.exists?(slug: "empresab")

    perform_enqueued_jobs(only: Platform::ProvisionTenantJob)
    perform_enqueued_jobs(only: Platform::ProvisionTenantJob) do
      assert_enqueued_jobs 1, only: Organizations::PublishModelJob do
        assert_raises(Platform::ReferenceDemo::ProductJobPending) do
          Platform::ReferenceDemo.call(operations_email: OPERATIONS_EMAIL, password: TEST_PASSWORD)
        end
      end
    end
    assert Platform::Organization.find_by!(slug: "empresab").success?
    assert_no_enqueued_jobs(only: Organizations::PublishModelJob) do
      assert_raises(Platform::ReferenceDemo::ProductJobPending) do
        Platform::ReferenceDemo.call(operations_email: OPERATIONS_EMAIL, password: TEST_PASSWORD)
      end
    end
    perform_enqueued_jobs(only: Organizations::PublishModelJob)
    seed
    Tenancy::Record.with_tenant("empresaa") { assert_equal 4, rows(TICKET).count }
  end

  test "keeps an occupied slug and all its tenant data under the original account" do
    original = provision_organization(platform_users(:one), "empresaa")
    project_id = Tenancy::Record.with_tenant("empresaa") { Organizations::Project.sole.id }

    log = capture_rails_log { seed }
    assert_includes log, "empresaa belongs to another account"
    assert_equal original.created_by_platform_user_id, Platform::Organization.find_by!(slug: "empresaa").created_by_platform_user_id
    assert_not Platform::User.exists?(email: "ana@empresaa.example")
    Tenancy::Record.with_tenant("empresaa") do
      assert_equal "Acme", Organizations::Project.find(project_id).name
      assert_empty Organizations::Model.all
      assert_not Organizations::User.exists?(email: OPERATIONS_EMAIL)
    end
    assert Platform::Organization.find_by!(slug: "empresab").success?
  end

  test "the existing HTML and API enforce the demo permissions without logging credentials" do
    token = nil
    basic = basic_header(SOFIA, TEST_PASSWORD)
    output = capture_rails_log do
      seed
      host! tenant_api_host("empresaa")
      project, own_titles, other_titles, other_id = Tenancy::Record.with_tenant("empresaa") do
        sofia = Organizations::User.find_by!(email: SOFIA)
        tickets = rows(TICKET)
        own = tickets.where(owned_by_id: sofia.id)
        others = tickets.where.not(owned_by_id: sofia.id)
        [ Organizations::Project.sole, own.pluck(:titulo), others.pluck(:titulo), others.first.id ]
      end

      check_html_list(SOFIA, project, own_titles, other_titles)
      get tenant_record_path(project, TICKET, other_id)
      assert_response :not_found
      get tenant_records_path(project, TECHNICIAN)
      assert_response :forbidden
      delete tenant_logout_path
      assert_response :redirect
      check_html_list(TIAGO, project, own_titles + other_titles, [])

      token = issue_token(SOFIA, slug: "empresaa")
      headers = bearer_header(token)
      api = "/api/projects/#{project.identifier}"
      get "#{api}/#{TICKET}", headers: basic, as: :json
      assert_response :success
      assert_equal own_titles.sort, json_data.pluck("titulo").sort
      get "#{api}/#{TICKET}/#{other_id}", headers:, as: :json
      assert_response :not_found
      get "#{api}/#{TECHNICIAN}", headers:, as: :json
      assert_response :forbidden

      get api, headers: basic_header("ana@empresaa.example", TEST_PASSWORD), as: :json
      assert_response :success
      assert_includes json_data.fetch("models").pluck("identifier"), TICKET
      get "#{api}/#{TICKET}", headers: basic_header(TIAGO, TEST_PASSWORD), as: :json
      assert_response :success
      assert_equal (own_titles + other_titles).sort, json_data.pluck("titulo").sort
    end

    credentials = {
      "test password" => TEST_PASSWORD, "operations email" => OPERATIONS_EMAIL,
      "JWT" => token, "Basic authorization" => basic.fetch("Authorization")
    }
    leaked = credentials.keys.select { |label| output.include?(credentials.fetch(label)) }
    leaked << "password digest" if fixture_passwords.any? { |digest| output.include?(digest) }
    assert_empty leaked
  end

  private

  def seed
    run_product_jobs { Platform::ReferenceDemo.call(operations_email: OPERATIONS_EMAIL, password: TEST_PASSWORD) }
  end

  def run_product_jobs(&block)
    perform_enqueued_jobs(only: [ Platform::ProvisionTenantJob, Organizations::PublishModelJob ], &block)
  end

  def rows(identifier)
    Organizations::Model::Entry.for(Organizations::Model.find_by!(identifier:))
  end

  def demo_snapshot
    tenants = %w[ empresaa empresab ].map do |slug|
      Tenancy::Record.with_tenant(slug) do
        models = Organizations::Model.order(:id)
        [
          Organizations::User.order(:id).ids, Organizations::Membership.order(:id).ids,
          Organizations::Permission.order(:id).ids, Organizations::Project.order(:id).ids,
          models.ids, Organizations::ModelAttribute.order(:id).ids,
          models.map { |model| Organizations::Model::Entry.for(model).order(:id).ids }
        ]
      end
    end
    [ Platform::Organization.order(:id).ids, ActiveStorage::Blob.order(:id).ids, ActiveStorage::Attachment.order(:id).ids, tenants ]
  end

  def fixture_passwords
    portal = Platform::User.where(email: %w[ ana@empresaa.example bruno@empresab.example ]).order(:email).pluck(:password_digest)
    tenant = Tenancy::Record.with_tenant("empresaa") do
      Organizations::User.where(email: [ SOFIA, TIAGO ]).order(:email).pluck(:password_digest)
    end
    portal + tenant
  end

  def assert_ticket_schema
    ticket = rows(TICKET)
    assert_equal "p1_chamado_ab12cd", ticket.table_name
    assert_equal %w[ categoria_id created_at descricao discarded_at id owned_by_id situacao titulo updated_at ], ticket.column_names.sort
    %w[ titulo situacao categoria_id ].each { |name| assert_not ticket.columns_hash.fetch(name).null }
    assert_equal :text, ticket.columns_hash.fetch("titulo").type
    assert_equal :text, ticket.columns_hash.fetch("descricao").type
    assert_equal :string, ticket.columns_hash.fetch("situacao").type
    assert_equal :integer, ticket.columns_hash.fetch("categoria_id").type
    assert ticket.connection.foreign_key_exists?(ticket.table_name, "organizations_users", column: "owned_by_id")
  end

  def assert_role_permissions(project)
    actions = PermissionMatrix::ACTIONS
    {
      "Solicitante" => { TICKET => [ actions, "own" ], CATEGORY => [ %w[ read ], "all" ], COMMENT => [ %w[ read create ], "all" ] },
      "Técnico" => { TICKET => [ actions, "all" ], CATEGORY => [ %w[ read ], "all" ], COMMENT => [ actions, "all" ], TECHNICIAN => [ actions, "all" ] }
    }.each do |name, grants|
      role = Organizations::Role.find_by!(name:)
      expected = grants.flat_map do |resource, (verbs, scope)|
        verbs.map { |verb| [ project.identifier, resource, verb, scope ] }
      end
      expected << [ "*", "api", "read", "all" ]
      assert_equal expected.sort, role.permissions.pluck(:project, :resource, :action, :scope).sort
    end
  end

  def check_html_list(email, project, present_titles, absent_titles)
    post tenant_login_path, params: { email:, password: TEST_PASSWORD }
    assert_response :redirect
    get tenant_records_path(project, TICKET)
    assert_response :success
    assert_select "table tbody tr", count: present_titles.size
    present_titles.each { |title| assert_select "table tbody", text: /#{Regexp.escape(title)}/ }
    absent_titles.each { |title| assert_select "table tbody", text: /#{Regexp.escape(title)}/, count: 0 }
  end

  def capture_rails_log
    output = StringIO.new
    logger = ActiveSupport::Logger.new(output)
    Rails.logger.broadcast_to(logger)
    yield
    output.string
  ensure
    Rails.logger.stop_broadcasting_to(logger)
  end
end
