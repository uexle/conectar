class PublicFrame
  # The footer of the landing and the public guide, one and the same: the graphite band (the dark
  # tokens in both themes), the monotone lockup and the line under it, the Product · Docs · Account
  # columns and a last row with "— conectar · 2026" (fixed, as the spec and the board) and the theme and language buttons. Two columns
  # below lg, the brand taking the first cell.
  class Footer < ViewComponent::Base
    KICKER = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    LINK = "rounded-ui-sm text-ui-body text-ui-text-2 no-underline transition-colors duration-[120ms] ease-ui hover:text-ui-text " \
           "#{Ui::Base::FOCUS_RING}".freeze

    def initialize(signed_in:)
      @signed_in = signed_in
    end

    private

    def columns
      {
        product: [ [ :journey, "/#how-it-works" ], [ :api, "/#documentation" ], [ :pricing, "/#pricing" ] ],
        docs: [ [ :guide, helpers.docs_path ], [ :authentication, helpers.docs_path(section: "authentication") ], [ :errors, helpers.docs_path(section: "errors") ] ],
        account: @signed_in ? [ [ :dashboard, helpers.dashboard_path ] ] : [ [ :login, helpers.login_path ], [ :signup, helpers.signup_path ] ]
      }
    end
  end
end
