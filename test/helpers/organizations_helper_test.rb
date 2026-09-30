require "test_helper"

class OrganizationsHelperTest < ActionView::TestCase
  test "fills through the current step" do
    organization = Platform::Organization.new

    assert_equal %w[ unrequested requested processing outcome ], organization_steps(organization)
    assert_equal [ "step", "step", "step", "step" ], step_classes(organization)
    assert_equal "Ready", organization_step_label(organization, "outcome")

    organization = register("fillrequested")
    assert_equal [ "step step-success", "step step-success", "step", "step" ], step_classes(organization)

    organization.update_columns(status: "processing")
    assert_equal [ "step step-success", "step step-success", "step step-success", "step" ], step_classes(organization.reload)

    organization.update_columns(status: "success")
    assert_equal [ "step step-success" ] * 4, step_classes(organization.reload)
  end

  test "cancel path fills warning through the current step" do
    organization = register("fillcancel")
    organization.cancel

    assert_equal %w[ unrequested requested canceling canceled ], organization_steps(organization)
    assert_equal [ "step step-warning", "step step-warning", "step step-warning", "step" ], step_classes(organization)
    assert_equal "Canceling", organization_step_label(organization, "canceling")

    organization.update!(status: "canceled", retry_available_at: 1.minute.ago)
    assert_equal [ "step step-warning" ] * 4, step_classes(organization)
    assert_equal "Canceled", organization_step_label(organization, "canceled")
  end

  test "error fills every step" do
    organization = register("fillerror", platform_users(:two))
    organization.update!(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)

    assert_equal [ "step step-error" ] * 4, step_classes(organization)
    assert_equal "Error", organization_step_label(organization, "outcome")
  end

  test "builds the tenant origin from the current request" do
    assert_equal "http://acme.conectar.localhost", organization_origin("acme")
  end

  test "uses https for the tenant origin on an ssl request" do
    @request.env["HTTPS"] = "on"

    assert_equal "https://acme.conectar.localhost", organization_origin("acme")
  end

  test "formats the retry clock" do
    organization = register("fillclock", platform_users(:two))
    freeze_time do
      organization.update!(status: "error", retry_available_at: 1.hour.from_now + 2.minutes + 3.seconds)

      assert_equal "01:02:03", organization_retry_clock(organization)
      assert_equal (organization.retry_available_at.to_f * 1000).round, organization_retry_at_ms(organization)
    end
  end

  private
  def register(slug, platform_user = platform_users(:one))
    Platform::Organization.register(platform_user:, name: "Acme", slug:)
  end

  def step_classes(organization)
    4.times.map { |index| organization_step_class(organization, index) }
  end
end
