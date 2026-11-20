module Landing
  class ProductWindow < ViewComponent::Base
    ORIGIN = "https://lojaaurora.conectar.app".freeze
    RECORD_PATH = "/api/projects/loja/pedidos/#{OrderGrid::FEATURED_ORDER.id}".freeze
    FRAME = "min-w-0 overflow-hidden rounded-ui-xl border border-ui-border bg-ui-surface"
    KICKER = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    STATES = %i[grid model publish fill connect track].freeze

    def self.record_json
      order = OrderGrid::FEATURED_ORDER
      JSON.pretty_generate(data: { id: order.id, codigo: "PED-#{order.id}", cliente_id: order.customer_id,
                                   status: order.status, total: order.total })
    end

    def initialize(state:, framed: true)
      raise ArgumentError, "unknown product state #{state}" unless STATES.include?(state)

      @state = state
      @framed = framed
    end

    private

    def grid? = @state.in?(%i[grid fill])
  end
end
