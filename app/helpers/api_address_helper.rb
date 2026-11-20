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

  # The "Copy the API address" action: an icon button that declares C, and the toasts of its result.
  # `html:` goes on its wrapper (a class per viewport, for a variant).
  # A list's action steps aside while a side panel is open: the panel's record is the view then, and
  # two visible actions with one key would leave the key with none.
  BESIDE_PANEL = "group-has-[[data-side-panel]:not(:empty)]/shell:hidden"

  def copy_api_address(path, listing: nil, size: :sm, html: {})
    address = api_address(path, listing:) or return

    render "api_addresses/copy", address:, size:, html:
  end

  private
  def api_address?
    respond_to?(:current_tenant_user) && current_tenant_user&.allow?(:api, :read, project: "*")
  end
end
