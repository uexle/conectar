class Platform::ReferenceDemoSeedJob < ApplicationJob
  retry_on StandardError, wait: 1.minute, attempts: 5
  retry_on Platform::ReferenceDemo::ProductJobPending, wait: 5.seconds, attempts: 30
  retry_on Platform::ReferenceDemo::ProvisioningCooldown, wait: 5.minutes, attempts: 15

  def perform
    # The storage volume is shared by all app processes and deploys on the production host.
    File.open(Rails.root.join("storage/reference-demo-seed.lock"), File::WRONLY | File::CREAT, 0o600) do |lock|
      lock.flock(File::LOCK_EX)
      Platform::ReferenceDemo.call(operations_email: Platform::StaffCredentials.email)
    end
  end
end
