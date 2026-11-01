# Quando o ambiente ficou pronto e quantas vezes o Início o recebeu com as boas-vindas (#341): depois de
# alguns acessos ou de alguns dias o Início mostra só o atalho.
class AddWelcomeToPlatformOrganizations < ActiveRecord::Migration[8.1]
  def change
    add_column :platform_organizations, :ready_at, :datetime
    add_column :platform_organizations, :welcome_views, :integer, null: false, default: 0

    reversible do |direction|
      direction.up do
        # Quem já estava pronto não recebe as boas-vindas de novo.
        execute "UPDATE platform_organizations SET ready_at = updated_at, welcome_views = 3 WHERE status = 'success'"
      end
    end
  end
end
