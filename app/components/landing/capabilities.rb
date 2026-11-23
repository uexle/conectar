module Landing
  class Capabilities < ViewComponent::Base
    KICKER = Page::KICKER
    TILE = "min-w-0 space-y-2 p-5 lg:p-8 max-lg:shrink-0 max-lg:basis-[min(327px,calc(100%-12px))] " \
           "max-lg:snap-start max-lg:rounded-ui-lg max-lg:border max-lg:border-ui-border"
    MINI = "mt-6 overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface text-ui-cell"
    PERMISSIONS = {
      pedidos: [ true, true, true, false, "own" ],
      clientes: [ true, true, false, false, "all" ],
      produtos: [ true, false, false, false, "all" ]
    }.freeze

    private

    def isolation_tree
      tenants = %w[lojaaurora clinicavida oficinatorque]
      branches = tenants.each_with_index.flat_map do |tenant, index|
        last = index == tenants.length - 1
        [
          safe_join([ last ? "└─ " : "├─ ", tag.span(tenant, class: "text-ui-text"), ".conectar.app" ]),
          "#{last ? '   ' : '│  '}└─ #{t('landing.isolation.database')}"
        ]
      end
      safe_join([ "conectar.app", "│", *branches ], "\n")
    end

    def introduction(key, lede: t("landing.#{key}.lede"))
      safe_join([
        tag.p(t("landing.#{key}.kicker"), class: KICKER),
        tag.h3(class: Page::SUBTITLE) { block_given? ? yield : t("landing.#{key}.title") },
        tag.p(lede, class: "max-w-[46ch] text-ui-body text-ui-text-2")
      ])
    end
  end
end
