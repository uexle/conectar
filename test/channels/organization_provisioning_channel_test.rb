require "test_helper"

class OrganizationProvisioningChannelTest < ActionCable::Channel::TestCase
  setup do
    @organization = Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
    @signed = Turbo::StreamsChannel.signed_stream_name([ @organization, :provisioning ])
  end

  test "the platform user who created the organization subscribes and hears its stream" do
    stub_connection current_platform_user: platform_users(:one), current_user: nil

    subscribe signed_stream_name: @signed

    assert subscription.confirmed?
    assert_has_stream Turbo::StreamsChannel.verified_stream_name(@signed)
  end

  test "another platform user with the same signed name is rejected" do
    stub_connection current_platform_user: platform_users(:two), current_user: nil

    subscribe signed_stream_name: @signed

    assert subscription.rejected?
  end

  test "whoever signs in after the owner of the old connection subscribes to their own stream" do
    other = Platform::Organization.register(platform_user: platform_users(:two), name: "Beta", slug: "betaorg")
    platform_users(:one).sessions.create!.destroy
    stub_connection current_platform_user: platform_users(:two), current_user: nil

    subscribe signed_stream_name: Turbo::StreamsChannel.signed_stream_name([ other, :provisioning ])

    assert subscription.confirmed?
  end

  test "a tenant connection, without a platform user, is rejected" do
    stub_connection current_platform_user: nil, current_user: Struct.new(:id).new(1)

    subscribe signed_stream_name: @signed

    assert subscription.rejected?
  end

  test "a tampered name, another organization's or another topic of the same one is rejected" do
    other = Platform::Organization.register(platform_user: platform_users(:two), name: "Beta", slug: "betaorg")
    stub_connection current_platform_user: platform_users(:one), current_user: nil

    [
      "#{@signed}x",
      Turbo::StreamsChannel.signed_stream_name([ other, :provisioning ]),
      Turbo::StreamsChannel.signed_stream_name([ @organization, :other ]),
      Turbo::StreamsChannel.signed_stream_name(@organization)
    ].each do |name|
      subscribe signed_stream_name: name
      assert subscription.rejected?, "subscribed with #{name}"
    end
  end
end
