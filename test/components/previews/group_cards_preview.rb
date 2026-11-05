class GroupCardsPreview < ViewComponent::Preview
  ITEMS = [
    { id: 1, name: "Owners", url: "/groups?record=1", protected: true,
      members: [ { name: "Ana Lima" } ], roles: %w[ Owner ] },
    { id: 2, name: "Stock", url: "/groups?record=2", protected: false,
      members: [ { name: "Rafael Costa" }, { name: "Mariana Souza" }, { name: "Diego Alves" }, { name: "Ana Lima" } ],
      roles: %w[ Stock Purchases Compras Financeiro ] }
  ].freeze

  def default
    render GroupCards.new(items: ITEMS, current: 2)
  end

  def empty
    render GroupCards.new(items: [])
  end
end
