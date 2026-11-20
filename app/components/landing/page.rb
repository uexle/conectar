module Landing
  class Page < ViewComponent::Base
    CHAPTERS = %i[model publish fill connect track].freeze
    SECTION = "scroll-mt-16 border-t border-ui-border py-16 md:py-24 lg:px-6 xl:py-32"
    HEADING = "max-w-[42.5rem] space-y-3 pb-8 lg:space-y-4 lg:pb-16"
    TITLE = "text-[28px]/8 font-semibold tracking-[-0.02em] lg:text-[40px]/[44px]"
    LEDE = "text-base/6 text-ui-text-2 lg:text-lg/7"
    KICKER = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    CARD = "min-w-0 rounded-ui-lg border border-ui-border bg-ui-surface"
    TILE = "#{CARD} snap-start p-5 lg:p-8"
    SUBTITLE = "text-xl/7 font-semibold"
    RAMP = " .:-=+*#".freeze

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
      tag.ul(class: "space-y-2 text-ui-body text-ui-text-2") do
        safe_join(items.map do |item|
          tag.li(class: "flex gap-2.5") do
            safe_join([ tag.span("[+]", class: "font-ui-mono text-ui-text-3", aria: { hidden: true }), item ])
          end
        end)
      end
    end

    def ascii
      # The approved density field at t = 0. A single decorative block stays legible without JS.
      @ascii ||= Array.new(34) do |row|
        Array.new(100) do |column|
          u = column * 0.085 + Math.sin(row * 0.21) * 0.9
          q = row * 0.17
          density = 0.5 + 0.26 * Math.sin(1.3 * u) + 0.16 * Math.sin(1.9 * q + 0.7 * u) + 0.1 * Math.sin(2.3 * (u + q))
          RAMP[(density * RAMP.length).to_i.clamp(0, RAMP.length - 1)]
        end.join
      end.join("\n")
    end

    def api_panels
      guide = Api::Guide.new(origin: ProductWindow::ORIGIN, schemes: %w[bearer])
      show = guide.section("records-show").with(path: ProductWindow::RECORD_PATH)
      request = guide.request_variants(show).map { |variant| variant.merge(match: variant[:match].slice("lang")) }
      success = show.responses.first.with(body: ProductWindow.record_json)
      errors = guide.section("errors").responses.select { |response| [ 401, 403, 429 ].include?(response.code) }
      responses = [ success, *errors ]
      status_tabs = responses.each_with_index.map { |response, index| { value: index.to_s, label: response.label, tone: response.tone } }

      [
        Ui::CodePanel.new(id: "landing-request", label: t("docs.show.request"), region_label: t("docs.show.request_example"),
                          selectors: [ { key: "lang", label: t("docs.show.language"), mono: true,
                                         tabs: Api::Guide::LANGUAGES.map { |value, label| { value:, label: } } } ], variants: request),
        Ui::CodePanel.new(id: "landing-response", label: t("docs.show.response"), region_label: t("docs.show.response_example"),
                          selectors: [ { key: "status", label: t("docs.show.status"), mono: true, select: true, tabs: status_tabs } ],
                          variants: guide.response_variants(show.with(responses: responses)))
      ]
    end
  end
end
