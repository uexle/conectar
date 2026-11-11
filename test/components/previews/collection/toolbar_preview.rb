# The collection toolbar over the organizations' listing (the admin catalog has a status that
# filters): idle, with a search, two values of a filter and an order, and in the dark theme.
class Collection::ToolbarPreview < ViewComponent::Preview
  def default = render_toolbar

  def filtered = render_toolbar(q: "acme", filter: { status: %w[ success error ] }, sort: "name", dir: "desc")

  def dark = render_toolbar(dark: true, filter: { status: %w[ error ] })

  private

  def render_toolbar(dark: false, **params)
    listing = Formable::Listing.for(Platform::Organization.none, ActionController::Parameters.new(params))
    url = ->(**changes) { "?#{params.merge(changes).compact.to_query}" }
    toolbar = Collection::Toolbar.new(listing:, path: "#", url:, labels: { "status" => "Status" }, search_label: "Search organizations")
    render_with_template(template: "collection/toolbar_preview/toolbar", locals: { toolbar:, dark: })
  end
end
