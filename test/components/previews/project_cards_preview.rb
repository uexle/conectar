class ProjectCardsPreview < ViewComponent::Preview
  ITEMS = [
    { id: 1, name: "Loja Aurora", identifier: "k3f9x2m1q8zt", tables: %w[ Pedidos Clientes Produtos Fornecedores ], drafts: 1, groups: 4 },
    { id: 2, name: "Atacado", identifier: "q8zt3f9xk2m1", tables: %w[ Produtos Fornecedores ], drafts: 0, groups: 3 },
    { id: 3, name: "Nova Loja", identifier: "m1q8zt3f9xk2", tables: [], drafts: 0, groups: 1 },
    { id: 4, name: "Rascunhos", identifier: "x2m1q8zt3f9k", tables: %w[ Notas ], drafts: 2, groups: 2 }
  ].freeze

  def default
    render ProjectCards.new(items: ITEMS, current: 1, selected: 2)
  end
end
