# The tenant API's address of the current view (docs/reference/keyboard.md § Copiar endereço da API):
# absolute, on the request's origin. Only on the tenant and for who has the `api` permission; the
# admin and the portal have no /api, and share the People and access views with no button there.
module ApiAddressHelper
  # `path`: the API path of the view; `listing:` a grid's Formable::Listing, whose query goes along.
  def api_address(path, listing: nil)
    return unless api_address?

    query = listing&.query.presence
    [ request.base_url, path, ("?#{query.to_query}" if query) ].join
  end

  # The "Copy the API address" action: a hidden command that declares C (no button on screen; C and the
  # palette press it), and the toasts of its result. `html:` goes on its wrapper (a class per viewport,
  # for a variant). One C at a time: a list's action steps aside while a side panel is open (the panel's
  # record is the view then), since two actions in view with one key would leave the key with none.
  BESIDE_PANEL = "group-has-[[data-side-panel]:not(:empty)]/shell:hidden"

  def copy_api_address(path, listing: nil, html: {})
    address = api_address(path, listing:) or return

    render "api_addresses/copy", address:, html:
  end

  private
  def api_address?
    respond_to?(:current_tenant_user) && current_tenant_user&.allow?(:api, :read, project: "*")
  end
end
