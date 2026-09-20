class Platform::ProvisionTenantJob < ApplicationJob
  def perform(organization)
    demo_pause
    if begin_provision(organization)
      demo_pause
      complete(organization, "success")
    end
  end

  private
  def demo_pause
    sleep 5 if Rails.env.development?
  end

  def begin_provision(organization)
    organization.with_lock do
      organization.reload
      if organization.canceling?
        complete_locked(organization, "canceled")
        return false
      end
      return false unless organization.requested?

      organization.update!(status: "processing")
      true
    end
  end

  def complete(organization, outcome)
    organization.with_lock do
      organization.reload
      complete_locked(organization, outcome)
    end
  end

  def complete_locked(organization, outcome)
    retry_at = %w[ error canceled ].include?(outcome) ? Platform::Organization::RETRY_AFTER.from_now : nil
    organization.update!(status: outcome, retry_available_at: retry_at)
  end
end
