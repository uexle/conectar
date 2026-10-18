require "test_helper"

class ApplicationMailerTest < ActiveSupport::TestCase
  test "is configured in development and test without credentials" do
    assert_predicate ApplicationMailer, :configured?
    assert_equal ApplicationMailer::DEVELOPMENT_FROM, ApplicationMailer.sender
  end

  test "production needs smtp address and from" do
    with_production(address: "smtp.example.com", from: "conectar <no-reply@example.com>") do
      assert_predicate ApplicationMailer, :configured?
      assert_equal "conectar <no-reply@example.com>", ApplicationMailer.sender
    end
  end

  test "production without from is not configured and has no sender" do
    with_production(address: "smtp.example.com") do
      assert_not_predicate ApplicationMailer, :configured?
      assert_nil ApplicationMailer.sender
    end
  end

  test "production without address is not configured" do
    with_production(from: "conectar <no-reply@example.com>") do
      assert_not_predicate ApplicationMailer, :configured?
    end
  end

  test "production without smtp credentials is not configured" do
    with_production(nil) do
      assert_not_predicate ApplicationMailer, :configured?
    end
  end

  private
  def with_production(smtp)
    credentials = Rails.application.credentials
    credentials.define_singleton_method(:smtp) { smtp }
    previous_env = Rails.env
    Rails.env = "production"
    yield
  ensure
    Rails.env = previous_env
    credentials.singleton_class.remove_method(:smtp)
  end
end
