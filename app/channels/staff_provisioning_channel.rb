# Separate from the portal owner's stream: only current restricted staff may listen.
class StaffProvisioningChannel < Turbo::StreamsChannel
  # A standard Turbo bearer token would also work on the unrestricted base channel.
  # Binding it to this purpose makes the current staff checks unavoidable.
  def self.signed_stream_name
    Turbo.signed_stream_verifier.generate("staff_provisioning", purpose: name)
  end

  def self.verified_stream_name(token)
    Turbo.signed_stream_verifier.verified(token, purpose: name)
  end

  def subscribed
    return reject unless Tenancy::Host.kind(ActionDispatch::Request.new(connection.env).host) == :admin

    user = Platform::User.find_by(id: current_platform_user&.id)
    return reject unless user&.admin? && user.allow?(:organizations, :read)
    return reject unless verified_stream_name_from_params == "staff_provisioning"

    super
  end
end
