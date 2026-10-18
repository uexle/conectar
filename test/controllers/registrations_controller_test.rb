require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "new" do
    get signup_url
    assert_response :success
    assert_select "nav", false
    assert_select "img[alt=?]", "conectar"
    assert_select "title", text: "Create your account · conectar"
    assert_select "h1", false
    assert_select "label", text: "First name"
    assert_select "input[name=?][placeholder=?]", "platform_user[first_name]", "Enter your first name"
    assert_select "a[href=?]", login_path, text: "Log in"
  end

  test "create with valid details" do
    assert_difference -> { Platform::User.count }, +1 do
      post signup_url, params: {
        platform_user: {
          first_name: "Ada",
          last_name: "Lovelace",
          email: "ada@example.com",
          password: "password",
          password_confirmation: "password"
        }
      }
    end

    assert_redirected_to dashboard_url
    assert cookies[:session_token]
    assert Platform::User.find_by(email: "ada@example.com").groups.exists?(identifier: "users")
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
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

  test "create without a password creates no user and no session" do
    [ nil, "" ].each do |password|
      params = { first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com" }
      params[:password] = password unless password.nil?

      assert_no_difference [ -> { Platform::User.count }, -> { Platform::Session.count } ] do
        post signup_url, params: { platform_user: params }
      end

      assert_response :unprocessable_entity
      assert_select ".toast.toast-top.toast-center [data-flash=alert]", /Password can't be blank/
      assert_nil cookies[:session_token].presence
    end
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
end
