require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "shows the lockup, the navigation and the dashboard button" do
    get root_url

    assert_response :success
    assert_select "img[src=?][alt=?]", "/brand/full-logo-light.svg", "conectar"
    assert_select "nav a[href=?]", "#modeling"
    assert_select "nav a[href=?]", "#api"
    assert_select "nav button[type=button]", text: "Pricing"
    assert_select "a.btn-primary", text: "Dashboard"
  end

  test "anchors the sections the navigation points to" do
    get root_url

    assert_select "section#modeling h2"
    assert_select "section#api h2"
  end

  test "translates the headline" do
    get root_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "h1", text: "Modele seus dados, publique a API"
  end
end
