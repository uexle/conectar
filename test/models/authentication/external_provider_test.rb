require "test_helper"

class Authentication::ExternalProviderTest < ActiveSupport::TestCase
  test "development simulates Google without credentials; test and production never do" do
    assert_not Authentication::ExternalProvider.configured?
    with_rails_env("development") do
      assert Authentication::ExternalProvider.configured?
      ENV["GOOGLE_SIMULATE"] = "0"
      assert_not Authentication::ExternalProvider.configured?
    end
    with_rails_env("production") { assert_not Authentication::ExternalProvider.configured? }
  ensure
    ENV.delete("GOOGLE_SIMULATE")
  end

  test "credentials come from the environment and an absent pair means unconfigured" do
    assert_not Authentication::ExternalProvider.configured?

    ENV["GOOGLE_CLIENT_ID"] = "id"
    assert_not Authentication::ExternalProvider.configured?
    ENV["GOOGLE_CLIENT_SECRET"] = "secret"
    assert_equal({ client_id: "id", client_secret: "secret" }, Authentication::ExternalProvider.credentials)
  ensure
    ENV.delete("GOOGLE_CLIENT_ID")
    ENV.delete("GOOGLE_CLIENT_SECRET")
  end

  private

  def with_rails_env(name)
    previous = Rails.env
    Rails.env = name
    yield
  ensure
    Rails.env = previous
  end
end
