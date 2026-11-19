require "test_helper"

class StaffProvisioningChannelTest < ActionCable::Channel::TestCase
  setup { @signed = StaffProvisioningChannel.signed_stream_name }

  test "restricted staff with registry read subscribes" do
    stub_connection current_platform_user: platform_users(:staff), current_user: nil, request: ActionDispatch::Request.new("HTTP_HOST" => "admin.conectar.localhost")
    subscribe signed_stream_name: @signed
    assert subscription.confirmed?
    assert_has_stream "staff_provisioning"
  end

  test "portal users and tenant connections cannot reuse the global signed stream" do
    [ platform_users(:one), nil ].each do |user|
      stub_connection current_platform_user: user, current_user: nil, request: ActionDispatch::Request.new("HTTP_HOST" => "admin.conectar.localhost")
      subscribe signed_stream_name: @signed
      assert subscription.rejected?
    end
  end

  test "revoked read or restricted membership rejects even a cached staff user" do
    user = platform_users(:staff)
    assert user.allow?(:organizations, :read)
    platform_roles(:staff).permissions.where(resource: "organizations").delete_all
    stub_connection current_platform_user: user, current_user: nil, request: ActionDispatch::Request.new("HTTP_HOST" => "admin.conectar.localhost")
    subscribe signed_stream_name: @signed
    assert subscription.rejected?
  end

  test "removing restricted membership rejects a previously authorized user" do
    user = platform_users(:staff)
    assert user.admin?
    user.memberships.delete_all
    stub_connection current_platform_user: user, current_user: nil, request: ActionDispatch::Request.new("HTTP_HOST" => "admin.conectar.localhost")
    subscribe signed_stream_name: @signed
    assert subscription.rejected?
  end

  test "a staff session on the portal cannot subscribe to the global stream" do
    stub_connection current_platform_user: platform_users(:staff), current_user: nil, request: ActionDispatch::Request.new("HTTP_HOST" => "conectar.localhost")
    subscribe signed_stream_name: @signed
    assert subscription.rejected?
  end

  test "other streams and tampered signed names are rejected" do
    stub_connection current_platform_user: platform_users(:staff), current_user: nil, request: ActionDispatch::Request.new("HTTP_HOST" => "admin.conectar.localhost")
    [ "#{@signed}x", Turbo::StreamsChannel.signed_stream_name(:other), Turbo::StreamsChannel.signed_stream_name(:staff_provisioning), nil, "" ].each do |name|
      subscribe signed_stream_name: name
      assert subscription.rejected?
    end
  end
end

class StaffProvisioningBaseChannelTest < ActionCable::Channel::TestCase
  tests Turbo::StreamsChannel

  test "the staff purpose token cannot bypass authorization through the generic Turbo channel" do
    user = platform_users(:staff)
    signed = StaffProvisioningChannel.signed_stream_name
    platform_roles(:staff).permissions.where(resource: "organizations").delete_all
    stub_connection current_platform_user: user, current_user: nil
    subscribe signed_stream_name: signed
    assert subscription.rejected?
    assert_no_streams
  end
end
