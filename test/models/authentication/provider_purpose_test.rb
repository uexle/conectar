require "test_helper"

class Authentication::ProviderPurposeTest < ActiveSupport::TestCase
  test "each purpose keeps the origin, route, cookie, limits and refusal event of its flow" do
    rows = Authentication::ProviderPurpose::ALL.transform_values do |purpose|
      purpose.to_h.slice(:origin, :return_route, :verifier_cookie, :start_limit, :consume_limit, :rejection_event).values
    end

    assert_equal({
      "sign_in" => [ "google", :consume_tenant_google_sign_in_url, :google_verifier, :google_sign_in_start, :google_sign_in_consume, "session.google_rejected" ],
      "connect" => [ "google_connect", :consume_tenant_account_google_url, :google_connect_verifier, :google_connect_start, :google_connect_consume, "session.google_connect_rejected" ],
      "sign_up" => [ "google_sign_up", :consume_tenant_google_sign_up_url, :google_sign_up_verifier, :google_sign_up_start, :google_sign_up_consume, "session.google_sign_up_rejected" ]
    }, rows)
    Authentication::ProviderPurpose::ALL.each_value do |purpose|
      assert RateLimits::LIMITS.key?(purpose.start_limit)
      assert RateLimits::LIMITS.key?(purpose.consume_limit)
      assert Rails.application.routes.url_helpers.respond_to?(purpose.return_route)
    end
  end

  test "each proof takes the sub, its fields from the profile and its fields from the intent" do
    fields = Authentication::ProviderPurpose::ALL.transform_values { |purpose| [ purpose.proof_fields, purpose.profile_fields, purpose.intent_fields ] }

    assert_equal({
      "sign_in" => [ %i[ sub email email_verified ], %i[ email email_verified ], [] ],
      "connect" => [ %i[ sub session_id user_id ], [], %i[ session_id user_id ] ],
      "sign_up" => [ %i[ sub email email_verified first_name last_name ], %i[ email email_verified first_name last_name ], [] ]
    }, fields)
  end

  test "an intent is complete with the integer ids its purpose asks for" do
    connect = Authentication::ProviderPurpose.fetch("connect")

    assert connect.intent_complete?("session_id" => 1, "user_id" => 2)
    assert_not connect.intent_complete?("session_id" => 1)
    assert_not connect.intent_complete?("session_id" => "1", "user_id" => 2)
    assert_not connect.intent_complete?("session_id" => nil, "user_id" => nil)
    assert Authentication::ProviderPurpose.fetch("sign_in").intent_complete?({})
    assert Authentication::ProviderPurpose.fetch("sign_up").intent_complete?("session_id" => nil)
  end

  test "an unknown purpose raises on fetch and is nil on find" do
    [ "link", :sign_in, nil, "", 1 ].each do |name|
      assert_raises(ArgumentError) { Authentication::ProviderPurpose.fetch(name) }
      assert_nil Authentication::ProviderPurpose.find(name)
    end
    assert_equal Authentication::ProviderPurpose::SIGN_UP, Authentication::ProviderPurpose.find("sign_up")
  end
end
