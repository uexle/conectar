# O progresso do ambiente, só para quem o pediu. O nome assinado do stream é portador (quem o tiver
# assina), por isso o canal exige também a sessão da plataforma e que o stream seja o da organização
# dela. A conexão de um host de tenant não tem `current_platform_user`.
class OrganizationProvisioningChannel < Turbo::StreamsChannel
  def subscribed
    # Lida agora, não da associação guardada no usuário da conexão, que vive mais do que a página.
    organization = current_platform_user && Platform::Organization.find_by(created_by: current_platform_user)
    return reject unless organization && verified_stream_name_from_params == own_stream_name(organization)

    super
  end

  private
  # O mesmo nome que `turbo_stream_from organization, :provisioning` assina.
  def own_stream_name(organization) = [ organization.to_gid_param, "provisioning" ].join(":")
end
