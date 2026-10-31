require "test_helper"

class Portal::RegistrationsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "new" do
    get signup_url
    assert_response :success
    assert_select "nav", false
    assert_select "img[alt=?]", "conectar"
    assert_select "title", text: "Create your account · conectar"
    assert_select "h1", count: 1, text: "Create your account"
    assert_select "div.grid.grid-cols-1.sm\\:grid-cols-2 input[name=?]", "platform_user[first_name]"
    assert_select "div.grid.grid-cols-1.sm\\:grid-cols-2 input[name=?]", "platform_user[last_name]"
    assert_select "label", text: "First name"
    assert_select "input[name=?][placeholder=?]", "platform_user[first_name]", "Enter your first name"
    assert_select "a[href=?]", login_path, text: "Log in"
  end

  test "new explains that sign up is unavailable without configured mail" do
    with_mail_unconfigured do
      get signup_url

      assert_response :success
      assert_select "form[action=?]", signup_path, false
      assert_select "p", /unavailable/
      assert_select "a[href=?]", login_path, text: "Log in"
    end
  end

  test "create with a password creates nothing until the code is confirmed" do
    assert_no_difference [ -> { Platform::User.count }, -> { Platform::Session.count } ] do
      assert_enqueued_with(job: Authentication::EmailCodeJob) do
        post signup_url, params: { platform_user: signup_params(password: "password", password_confirmation: "password") }
      end
    end

    assert_redirected_to registration_email_code_url
    assert_nil cookies[:session_token].presence
    assert cookies["sign_up_code"].present?
  end

  test "create without a password is accepted and stages the account" do
    [ nil, "" ].each do |password|
      params = signup_params
      params[:password] = password unless password.nil?

      assert_no_difference -> { Platform::User.count } do
        assert_enqueued_with(job: Authentication::EmailCodeJob) { post signup_url, params: { platform_user: params } }
      end

      assert_redirected_to registration_email_code_url
    end
  end

  test "the staged code keeps the bcrypt digest and never the password or the code" do
    perform_enqueued_jobs do
      post signup_url, params: { platform_user: signup_params(password: "s3cret-pass", password_confirmation: "s3cret-pass") }
    end

    record = Platform::EmailCode.sign_up.last
    assert_nil record.user_id
    assert_equal "ada@example.com", record.email
    assert_equal "Ada", record.payload["first_name"]
    assert BCrypt::Password.new(record.payload["password_digest"]).is_password?("s3cret-pass")
    assert_no_match "s3cret-pass", record.attributes.to_json
    assert_no_match delivered_code, performed_jobs.map { |job| job[:args] }.inspect
    assert_no_match "s3cret-pass", performed_jobs.map { |job| job[:args] }.inspect
  end

  test "create refuses anything but a single address and sends nothing" do
    [ "ada@example.com, bob@example.com", "ada@example.com;bob@example.com", "ada@example.com bob@example.com",
      "ada@example.com\r\nBcc: bob@example.com" ].each do |email|
      assert_no_enqueued_jobs do
        post signup_url, params: { platform_user: signup_params(email:) }
      end

      assert_response :unprocessable_entity
      assert_select ".toast [data-flash=alert]", /Email is invalid/
      assert_nil cookies["sign_up_code"].presence
    end
    assert_equal 0, Platform::EmailCode.count
  end

  test "create refuses a list of addresses in pt-BR" do
    post signup_url, headers: { "Accept-Language" => "pt-BR" },
      params: { platform_user: signup_params(email: "ada@example.com, bob@example.com") }

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", /E-mail não é válido/
  end

  test "create without configured mail is not found" do
    with_mail_unconfigured do
      assert_no_enqueued_jobs { post signup_url, params: { platform_user: signup_params } }
      assert_response :not_found
    end
  end

  test "the email limit applies to the sign up request" do
    with_rate_limit_cache do
      post signup_url, params: { platform_user: signup_params }
      assert_no_enqueued_jobs only: Authentication::EmailCodeJob do
        post signup_url, params: { platform_user: signup_params }
      end

      assert_redirected_to signup_url
    end
  end

  test "create with a taken email" do
    assert_no_difference -> { Platform::User.count } do
      post signup_url, params: {
        platform_user: {
          first_name: "One",
          last_name: "User",
          email: platform_users(:one).email,
          password: "password",
          password_confirmation: "password"
        }
      }
    end

    assert_response :unprocessable_entity
    assert_select ".toast.toast-top.toast-center [data-flash=alert]", /already been taken/
    assert_select ".toast [data-controller=toast] button[data-action='toast#dismiss']"
  end

  test "create with multiple errors renders a toast per message" do
    post signup_url, headers: { "Accept-Language" => "pt-BR" }, params: {
      platform_user: {
        first_name: "Ada",
        last_name: "Lovelace",
        email: platform_users(:one).email,
        password: "password",
        password_confirmation: "mismatch"
      }
    }

    assert_response :unprocessable_entity
    assert_select ".toast.toast-top.toast-center [data-flash=alert]", count: 2
    assert_select "[data-flash=alert]", /Confirmação de senha não coincide/
    assert_select "[data-flash=alert]", /E-mail já está em uso/
    assert_select "[data-controller=toast]", count: 2
  end

  test "redirects an authenticated user to the dashboard" do
    sign_in_as(platform_users(:one))

    assert_no_difference -> { Platform::User.count } do
      get signup_url
    end

    assert_redirected_to dashboard_url
  end

  private
  def signup_params(**extra)
    { first_name: "Ada", last_name: "Lovelace", email: "ada@example.com" }.merge(extra)
  end
end
