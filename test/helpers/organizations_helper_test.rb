require "test_helper"

class OrganizationsHelperTest < ActionView::TestCase
  setup { @password_missing = false }

  test "without an organization the wizard starts on the plan and moves on with step=environment" do
    organization = Platform::Organization.new

    assert_equal :plan, setup_screen(organization)
    assert_equal :plan, setup_screen(organization, step: "creation")
    assert_equal :environment, setup_screen(organization, step: "environment")

    @password_missing = true
    assert_equal :password, setup_screen(organization, step: "environment")
  end

  test "an organization on its way shows its status and ignores the step" do
    organization = register("screenstatus")

    assert_equal :requested, setup_screen(organization, step: "environment")
    %w[ processing canceling ].each do |status|
      organization.update_columns(status:)
      assert_equal status.to_sym, setup_screen(organization, step: "environment")
    end
  end

  test "a waiting retry keeps the outcome; a released one opens the environment step on demand" do
    organization = register("screenretry")
    organization.update_columns(status: "error", retry_available_at: 1.hour.from_now)
    assert_equal :error, setup_screen(organization, step: "environment")

    organization.update_columns(status: "canceled", retry_available_at: 1.minute.ago)
    assert_equal :canceled, setup_screen(organization)
    assert_equal :environment, setup_screen(organization, step: "environment")
  end

  test "a ready organization is ready on the first look and the plain card afterwards" do
    organization = register("screenready")
    organization.update_columns(status: "success")

    assert_equal :ready, setup_screen(organization, ready: true)
    assert_equal :return, setup_screen(organization)
    assert_equal :shortcut, setup_screen(organization, welcoming: false)
  end

  test "places each screen in the four steps" do
    assert_equal 1, setup_step(:plan)
    assert_equal 2, setup_step(:environment)
    assert_equal 2, setup_step(:password)
    %i[ requested processing canceling canceled error ].each { |screen| assert_equal 3, setup_step(screen) }
    assert_equal 5, setup_step(:ready)
    assert_nil setup_step(:return)
    assert_nil setup_step(:shortcut)
    assert_equal %w[ Plan Environment Creation Ready ], setup_steps
  end

  test "builds the tenant origin from the current request" do
    assert_equal "http://acme.conectar.localhost", organization_origin("acme")
  end

  test "uses https for the tenant origin on an ssl request" do
    @request.env["HTTPS"] = "on"

    assert_equal "https://acme.conectar.localhost", organization_origin("acme")
  end

  private
  def sign_in_method_missing? = @password_missing

  def register(slug, platform_user = platform_users(:one))
    Platform::Organization.register(platform_user:, name: "Acme", slug:)
  end
end
