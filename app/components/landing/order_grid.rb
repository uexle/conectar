module Landing
  # The public demo uses a fixed set of rows and never opens or edits a tenant record.
  class OrderGrid < ViewComponent::Base
    Order = Data.define(:id, :customer, :customer_id, :status, :total, :tone)
    ORDERS = [
      Order.new(1042, "Mariana Souza", 82, "entregue", "480.00", :success),
      Order.new(1041, "Padaria Bom Dia", 71, "pago", "1250.00", :success),
      Order.new(1040, "João Pereira", 63, "em_aberto", "320.00", :neutral),
      Order.new(1039, "Oficina Vento", 54, "enviado", "790.00", :accent)
    ].freeze
    FEATURED_ORDER = ORDERS.fetch(1)

    def initialize(expanded: false)
      @expanded = expanded
    end

    private

    def rows = @expanded ? ORDERS : ORDERS.first(3)

    def currency(order)
      helpers.number_to_currency(order.total, unit: "R$", format: "%u %n")
    end
  end
end
