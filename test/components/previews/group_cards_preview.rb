class GroupCardsPreview < ViewComponent::Preview
  ITEMS = [
    { id: 1, name: "Owners", url: "/groups?record=1", protected: true,
      members: [ { name: "Ana Lima", first_name: "Ana" } ], roles: %w[ Owner ] },
    { id: 2, name: "Stock", url: "/groups?record=2", protected: false,
      members: [ { name: "Rafael Costa", first_name: "Rafael" }, { name: "Mariana Souza", first_name: "Mariana" },
                 { name: "Diego Alves", first_name: "Diego" }, { name: "Ana Lima", first_name: "Ana" } ],
      roles: %w[ Stock Purchases Compras Financeiro ] },
    { id: 3, name: "Sales", url: "/groups?record=3", protected: false,
      members: [ { name: "Rafael Costa", first_name: "Rafael" }, { name: "Mariana Souza", first_name: "Mariana" } ],
      roles: %w[ Seller ] },
    { id: 4, name: "Support", url: "/groups?record=4", protected: false, members: [], roles: [] }
  ].freeze

  def default
    render GroupCards.new(items: ITEMS, current: 2)
  end

  def empty
    render GroupCards.new(items: [])
  end
end
