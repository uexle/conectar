module Landing
  class ProductWindow < ViewComponent::Base
    ORIGIN = "https://lojaaurora.conectar.app".freeze
    ORDERS_PATH = "/api/projects/loja/pedidos".freeze
    RECORD_PATH = "#{ORDERS_PATH}/#{OrderGrid::FEATURED_ORDER.id}".freeze
    FRAME = "min-w-0 overflow-hidden rounded-ui-xl border border-ui-border bg-ui-bg shadow-ui-1"
    PROJECT = "Loja Aurora".freeze
    OWNER = "Ana Lima".freeze
    STATES = %i[grid model publish fill connect track].freeze
    ADDRESSES = {
      grid: "/loja/pedidos?record=1042", model: "/loja/estrutura", publish: "/loja/estrutura",
      fill: "/loja/pedidos", track: "/loja/pedidos?record=1041&tab=history"
    }.freeze
    RAIL = { home: "house", data: "table", structure: "tree-structure", people: "users", activity: "pulse" }.freeze

    def self.record_json(order: OrderGrid::FEATURED_ORDER, updated_at: "2026-10-18T13:42:08Z")
      JSON.pretty_generate(data: order.api_fields.merge(updated_at:))
    end

    def initialize(state:, framed: true)
      raise ArgumentError, "unknown product state #{state}" unless STATES.include?(state)

      @state = state
      @framed = framed
    end

    private

    def builder? = @state.in?(%i[model publish])
    def history? = @state == :track
    def hero? = @state == :grid

    def window_controls
      tag.span(class: "landing-window-controls", aria: { hidden: true }) do
        safe_join(Array.new(3) { tag.span })
      end
    end

    def title
      t(builder? ? "landing.mock.structure" : "landing.tables.pedidos")
    end
  end
end
