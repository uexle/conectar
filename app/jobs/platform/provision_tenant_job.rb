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
  # In development the stages are slowed down so the live status can be seen. The pause after the
  # "database" phase also keeps the page refresh it triggers away from Tenancy::Record.create_tenant,
  # which swaps the connection pool of ActiveRecord::Base for the whole process while it migrates.
  def demo_pause(seconds = 5)
    sleep seconds if Rails.env.development?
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

  # Cada fase é gravada (e transmitida) antes do trabalho dela, fora do tenant: um job enfileirado
  # dentro dele levaria o tenant junto.
  def provision(organization)
    slug = organization.slug
    seed = Organizations::Seed.new(**clone_attributes(organization.created_by), project_name: organization.name)
    destroy_existing_tenant(slug)
    advance(organization, "database")
    demo_pause(3)
    Tenancy::Record.create_tenant(slug)
    advance(organization, "structure")
    demo_pause(3)
    Tenancy::Record.with_tenant(slug) { seed.provision_access }
    advance(organization, "project")
    demo_pause(3)
    Tenancy::Record.with_tenant(slug) { seed.provision_owner_and_project }
  end

  def advance(organization, phase)
    organization.update!(provisioning_phase: phase)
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
