module Landing
  # Fictional rows shared by the window, the status example and its API response.
  class OrderGrid < ViewComponent::Base
    Order = Data.define(:id, :customer, :customer_id, :status, :total, :tone, :date) do
      def api_fields = { id:, codigo: "PED-#{id}", cliente_id: customer_id, status:, total: }
    end
    ORDERS = [
      Order.new(1042, "Mariana Souza", 318, "enviado", "1240.00", :neutral, "18/10/2026"),
      Order.new(1041, "Padaria Bom Dia", 207, "pago", "386.50", :accent, "18/10/2026"),
      Order.new(1040, "João Pereira", 63, "pago", "89.90", :accent, "17/10/2026"),
      Order.new(1039, "Clínica Vida", 54, "entregue", "2975.00", :success, "16/10/2026"),
      Order.new(1038, "Ana Ribeiro", 39, "em_aberto", "154.00", :warning, "16/10/2026"),
      Order.new(1036, "Lucas Martins", 26, "entregue", "47.80", :success, "14/10/2026"),
      Order.new(1035, "Escola Horizonte", 328, "pago", "3420.00", :accent, "14/10/2026"),
      Order.new(1034, "Beatriz Lima", 45, "entregue", "212.40", :success, "13/10/2026"),
      Order.new(1033, "Oficina Torque", 129, "em_aberto", "980.00", :warning, "12/10/2026"),
      Order.new(1032, "Café Ipê", 116, "cancelado", "64.00", :danger, "12/10/2026")
    ].freeze
    FEATURED_ORDER = ORDERS.fetch(1)
    INITIAL_ORDER = FEATURED_ORDER.with(status: "em_aberto", tone: :warning)

    STATUS_TONES = ORDERS.to_h { |order| [ order.status, order.tone ] }.freeze

    def initialize(state: nil, interactive: false)
      @state = state
      @interactive = interactive
    end

    private

    def embedded? = @state.present?
    def selected_id = @state == :grid ? ORDERS.first.id : FEATURED_ORDER.id

    def rows
      return ORDERS unless @state.nil? || @state == :grid

      source = embedded? ? ORDERS : ORDERS.first(3)
      source.map { |order| order == FEATURED_ORDER ? INITIAL_ORDER : order }
    end

    def featured_status?(order) = order.id == FEATURED_ORDER.id && @state.in?([ nil, :fill ])

    def currency(order)
      helpers.number_to_currency(order.total, unit: "R$", format: "%u %n")
    end
  end
end
