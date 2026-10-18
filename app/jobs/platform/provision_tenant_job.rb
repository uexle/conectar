class Platform::ProvisionTenantJob < ApplicationJob
  def perform(organization)
    demo_pause
    return unless begin_provision(organization)

    demo_pause
    provision(organization)
    complete(organization, "success")
  rescue StandardError => error
    destroy_existing_tenant(organization.slug)
    complete(organization, "error")
    Rails.error.report(error)
  end

  private
  def demo_pause
    sleep 5 if Rails.env.development?
  end

  def begin_provision(organization)
    organization.with_lock do
      organization.reload
      if organization.canceling?
        complete(organization, "canceled")
        return false
      end
      return false unless organization.requested?

      organization.update!(status: "processing")
      true
    end
  end

  def provision(organization)
    attributes = clone_attributes(organization.created_by)
    destroy_existing_tenant(organization.slug)
    Tenancy::Record.create_tenant(organization.slug) do
      Organizations::Seed.call(**attributes, project_name: organization.name)
    end
  end

  def clone_attributes(platform_user)
    {
      email: platform_user.email,
      first_name: platform_user.first_name,
      last_name: platform_user.last_name,
      password_digest: platform_user.password_digest,
      email_verified_at: platform_user.email_verified_at
    }
  end

  def destroy_existing_tenant(slug)
    return if slug.blank?
    return unless Tenancy::Record.tenant_exist?(slug)

    Tenancy::Record.destroy_tenant(slug)
  end

  def complete(organization, outcome)
    retry_at = %w[ error canceled ].include?(outcome) ? Platform::Organization::RETRY_AFTER.from_now : nil
    organization.update!(status: outcome, retry_available_at: retry_at)
  end
end
