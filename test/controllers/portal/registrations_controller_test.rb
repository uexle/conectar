require "test_helper"

class Portal::RegistrationsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "new" do
    get signup_url
    assert_response :success
    assert_select "nav", false
    assert_select "img[alt=?]", "conectar"
    assert_select "title", text: "Create account · conectar"
    assert_select "section[aria-labelledby] h1", count: 1, text: "Create account"
    assert_select "p", text: "Free. You create your environment afterwards."
    assert_select "div.grid.grid-cols-2" do
      assert_select "input[name=?][autocomplete=given-name]", "platform_user[first_name]"
      assert_select "input[name=?][autocomplete=family-name]", "platform_user[last_name]"
    end
    assert_select "div.grid.grid-cols-2 input[type=password]", false
    assert_select "input[name=?][type=password]", "platform_user[password]"
    assert_select "input[name=?][type=password]", "platform_user[password_confirmation]"
    assert_select "label", text: "First name"
    assert_select "p", text: "It does not change later. We will confirm it with a code."
    assert_select "p", text: "Without a password, you always log in with a code.", count: 0
    assert_select "label", text: /optional/i, count: 0
    assert_select "input[name=?][required]", "platform_user[password]"
    assert_select "input[name=?][required]", "platform_user[password_confirmation]"
    assert_select "a[href=?]", login_path, text: "Log in"
  end

  test "new explains that sign up is unavailable without configured mail" do
    with_mail_unconfigured do
      get signup_url

      assert_response :success
      assert_select "form[action=?]", signup_path, false
      assert_select "[role=note]", /Sign up is unavailable at the moment/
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

  test "create without a password or its confirmation is refused under the fields" do
    [ nil, "" ].each do |password|
      params = signup_params(password:, password_confirmation: password)
      params.compact!

      assert_no_difference -> { Platform::User.count } do
        assert_no_enqueued_jobs { post signup_url, params: { platform_user: params } }
      end

      assert_response :unprocessable_entity
      assert_select "p#platform_user_password-error"
      assert_select "p#platform_user_password_confirmation-error"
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

  test "the queued job carries the staged account only sealed, and no log holds it" do
    logs = capture_debug_logs do
      post signup_url, params: { platform_user: signup_params(first_name: "Augusta", last_name: "Byronesque") }
    end
    arguments = queued_arguments
    logs += capture_debug_logs { perform_enqueued_jobs }

    digest = Platform::EmailCode.sign_up.last.payload.fetch("password_digest")
    sealed = performed_jobs.last[:args].last.fetch("payload")
    assert_kind_of String, sealed
    [ digest, "Augusta", "Byronesque" ].each { |value| assert_no_match value, arguments }
    [ digest, "Byronesque", sealed ].each { |value| assert_no_match value, logs }
    assert_equal [ "ada@example.com" ], ActionMailer::Base.deliveries.last.to
  end

  test "create refuses anything but a single address and sends nothing" do
    [ "ada@example.com, bob@example.com", "ada@example.com;bob@example.com", "ada@example.com bob@example.com",
      "ada@example.com\r\nBcc: bob@example.com" ].each do |email|
      assert_no_enqueued_jobs do
        post signup_url, params: { platform_user: signup_params(email:) }
      end

      assert_response :unprocessable_entity
      assert_select "p#platform_user_email-error", "is invalid"
      assert_select "input#platform_user_email[aria-invalid=true]"
      assert_select "[data-flash]", false
      assert_nil cookies["sign_up_code"].presence
    end
    assert_equal 0, Platform::EmailCode.count
  end

  test "create refuses a list of addresses in pt-BR" do
    post signup_url, headers: { "Accept-Language" => "pt-BR" },
      params: { platform_user: signup_params(email: "ada@example.com, bob@example.com") }

    assert_response :unprocessable_entity
    assert_select "p#platform_user_email-error", "não é válido"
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

  test "an email that has an account gets the same answer as a new one, and no code" do
    assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) do
      post signup_url, params: { platform_user: signup_params(email: "new@example.com") }
    end
    fresh = [ response.status, response.location, flash.to_hash ]
    assert_redirected_to registration_email_code_url
    assert_kind_of String, enqueued_jobs.last[:args].last["payload"]
    clear_enqueued_jobs
    cookies.delete("sign_up_code")

    existing = platform_users(:one).email
    assert_no_difference [ -> { Platform::User.count }, -> { Platform::Session.count }, -> { Platform::EmailCode.count } ] do
      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) do
        post signup_url, params: { platform_user: signup_params(email: existing) }
      end
      assert_kind_of String, enqueued_jobs.last[:args].last["payload"]
      perform_enqueued_jobs
    end
    assert_equal fresh, [ response.status, response.location, flash.to_hash ]
    follow_redirect!
    assert_response :success
    assert_no_match(/already|in use|taken|já está em uso/i, response.body)
    assert_empty ActionMailer::Base.deliveries.select { |mail| mail.to.include?(existing) }
  end

  test "the email limit answers the same for an email that has an account" do
    with_rate_limit_cache do
      post signup_url, params: { platform_user: signup_params(email: platform_users(:one).email) }
      assert_redirected_to registration_email_code_url
      assert_no_enqueued_jobs only: Authentication::EmailCodeJob do
        post signup_url, params: { platform_user: signup_params(email: platform_users(:one).email) }
      end

      assert_redirected_to signup_url
      follow_redirect!
      assert_select "#toasts [data-flash=alert]"
    end
  end

  test "create with an email in use shows only the other errors under their fields" do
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
    assert_select "p.text-ui-danger", count: 1
    assert_select "p#platform_user_password_confirmation-error", /não coincide/
    assert_select "p#platform_user_email-error", false
    assert_select "[data-controller=ui--toast]", false
  end

  test "redirects an authenticated user to the dashboard" do
    sign_in_as(platform_users(:one))

    assert_no_difference -> { Platform::User.count } do
      get signup_url
    end

    assert_redirected_to dashboard_url
  end

  private
  # The serialized arguments, as Solid Queue keeps them in solid_queue_jobs.arguments.
  def queued_arguments
    enqueued_jobs.map { |job| job[:args] }.to_json
  end

  def signup_params(**extra)
    { first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "password", password_confirmation: "password" }.merge(extra)
  end
end
