# Uma aba com a grade de registros de um modelo aberta: o canal grava ao assinar, renova a cada
# sinal de vida e apaga ao sair. A pilha do topo lê só as vivas, de quem divide um grupo com quem vê.
class Organizations::Presence < Tenancy::Record
  TTL = 90.seconds

  belongs_to :organizations_user, class_name: "Organizations::User"
  belongs_to :model, class_name: "Organizations::Model"

  scope :live, -> { where(seen_at: TTL.ago..) }

  # Os outros presentes no modelo que dividem ao menos um grupo com `viewer`, cada um uma vez.
  def self.colleagues_of(viewer, model)
    shared = Organizations::Membership.where(group_id: viewer.memberships.select(:group_id)).select(:organizations_user_id)
    Organizations::User.where(id: live.where(model:).select(:organizations_user_id))
      .where(id: shared).where.not(id: viewer.id)
      .order(:first_name, :last_name, :id)
  end
end
