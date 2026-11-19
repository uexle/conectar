# Separate from the portal owner's stream: only current restricted staff may listen.
class StaffProvisioningChannel < Turbo::StreamsChannel
  def subscribed
    return reject unless Tenancy::Host.kind(connection.request.host) == :admin

    user = Platform::User.find_by(id: current_platform_user&.id)
    return reject unless user&.admin? && user.allow?(:organizations, :read)
    return reject unless verified_stream_name_from_params == "staff_provisioning"

    super
  end
end
