module Landing
  class Page < ViewComponent::Base
    CHAPTERS = %i[model publish fill connect track].freeze
    SECTION = "landing-composition-section landing-composition-divider scroll-mt-16"
    HEADING = "max-w-[42.5rem] space-y-3 pb-8 lg:space-y-4 lg:pb-16"
    TITLE = "text-[28px]/8 font-semibold tracking-[-0.02em] lg:text-[40px]/[44px]"
    LEDE = "text-base/6 text-ui-text-2 lg:text-lg/7"
    KICKER = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    CARD = "min-w-0 rounded-ui-lg border border-ui-border bg-ui-surface"
    SUBTITLE = "text-xl/7 font-semibold"
    # The reference's reduced-motion frame is independent of the request.
    ASCII_FRAME = begin
      ramp = " .:-=+*#"
      time = 9
      Array.new(38) do |row|
        Array.new(160) do |column|
          u = column * 0.085 + Math.sin(row * 0.21 + time * 0.35) * 0.9
          q = row * 0.17
          density = 0.5 + 0.26 * Math.sin(1.3 * u + time * 0.4) +
                    0.16 * Math.sin(1.9 * q - time * 0.3 + 0.7 * u) + 0.1 * Math.sin(2.3 * (u + q) + time * 0.55)
          ramp[(density * ramp.length).to_i.clamp(0, ramp.length - 1)]
        end.join
      end.join("\n")
    end.freeze

    def initialize(signed_in:)
      @signed_in = signed_in
    end

    private

    def account_path = @signed_in ? helpers.dashboard_path : helpers.signup_path
    def plan_path = @signed_in ? helpers.plan_path : helpers.signup_path

    def heading(key)
      tag.header(class: HEADING) do
        safe_join([
          tag.p(t("landing.#{key}.kicker"), class: KICKER),
          tag.h2(t("landing.#{key}.title"), id: "landing-#{key}-title", class: TITLE),
          (tag.p(t("landing.#{key}.lede"), class: LEDE) if I18n.exists?("landing.#{key}.lede"))
        ].compact)
      end
    end

    def points(items)
      tag.ul(class: "space-y-1 text-ui-body text-ui-text-2") do
        safe_join(items.map do |item|
          tag.li(class: "flex gap-2.5") do
            safe_join([ tag.span("[+]", class: "font-ui-mono text-ui-text-3", aria: { hidden: true }), tag.span(item) ])
          end
        end)
      end
    end

    def api_points
      [
        t("landing.api.points.authentication"),
        t("landing.api.points.envelope_html", envelope: api_term("{ data, meta }")),
        t("landing.api.points.pagination_html", page: api_term("page"), per_page: api_term("per_page")),
        t("landing.api.points.rate_limit_html", retry_after: api_term("Retry-After"))
      ]
    end

    def api_term(term)
      tag.code(term, class: "font-ui-mono text-ui-cell text-ui-text")
    end

    def api_panels
      guide = Api::Guide.new(origin: ProductWindow::ORIGIN, schemes: %w[bearer])
      orders = guide.section("records-list").with(path: "#{ProductWindow::ORDERS_PATH}?page=1")
      request = guide.request_variants(orders).map { |variant| variant.merge(match: variant[:match].slice("lang")) }
      sample = { data: [ OrderGrid::ORDERS.first.api_fields ],
                 meta: { page: 1, per_page: Api::Description::PER_PAGE, total: 3912 } }
      success = orders.responses.first.with(body: JSON.pretty_generate(sample), note: t("landing.api.list_note"))
      responses = [ success, *orders.responses.select { |response| [ 401, 403, 429 ].include?(response.code) } ]
      status_tabs = responses.each_with_index.map { |response, index| { value: index.to_s, label: response.label, tone: response.tone } }

      [
        Ui::CodePanel.new(id: "landing-request", label: t("docs.show.request"), region_label: t("docs.show.request_example"),
                          selectors: [ { key: "lang", label: t("docs.show.language"), mono: true,
                                         tabs: Api::Guide::LANGUAGES.map { |value, label| { value:, label: } } } ], variants: request),
        Ui::CodePanel.new(id: "landing-response", label: t("docs.show.response"), region_label: t("docs.show.response_example"), copyable: false,
                          selectors: [ { key: "status", label: t("docs.show.status"), mono: true, tabs: status_tabs } ],
                          variants: guide.response_variants(orders.with(responses: responses)))
      ]
    end
  end
end
