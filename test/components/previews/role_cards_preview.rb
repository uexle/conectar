class RoleCardsPreview < ViewComponent::Preview
  ITEMS = [
    { id: 1, name: "Owner", url: "/roles?record=1", protected: true, summary: "Sees, creates, edits and removes everything",
      groups: %w[ Owners ], hidden_groups: 0, people: [ { name: "Ana Lima" } ] },
    { id: 2, name: "Warehouse", url: "/roles?record=2", protected: false, summary: "Clinic: sees, creates and edits their own tables",
      groups: %w[ Stock Purchases Finance ], hidden_groups: 1,
      people: [ { name: "Rafael Costa" }, { name: "Mariana Souza" }, { name: "Diego Alves" }, { name: "Ana Lima" } ] },
    { id: 3, name: "Seller", url: "/roles?record=3", protected: false, summary: "Sees tables",
      groups: %w[ Sales ], hidden_groups: 0, people: [ { name: "Rafael Costa" }, { name: "Mariana Souza" } ] },
    { id: 4, name: "Support", url: "/roles?record=4", protected: false, summary: nil, groups: [], hidden_groups: 0, people: [] }
  ].freeze

  def default
    render RoleCards.new(items: ITEMS, current: 2)
  end

  def empty
    render RoleCards.new(items: [])
  end
end
