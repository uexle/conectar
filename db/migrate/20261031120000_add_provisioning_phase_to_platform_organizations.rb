# A fase em que o provisionamento está (#340), gravada só pelo job; nula até ele começar.
class AddProvisioningPhaseToPlatformOrganizations < ActiveRecord::Migration[8.1]
  def change
    add_column :platform_organizations, :provisioning_phase, :string
  end
end
