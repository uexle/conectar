# The band over the people list (P3): search, a group filter chip, "+ Filter", "X of Y" and the main action.
class ResourceToolbarPreview < ViewComponent::Preview
  FILTERS = [ { param: :group, label: "Groups", options: [ [ "Design", "1" ], [ "Members", "2" ], [ "Owners", "3" ] ] } ].freeze

  def default = render_with_template(locals: { query: { "group" => [ "1" ] }, count: 4, total: 12, note: nil, disabled: false })

  def empty = render_with_template(template: "resource_toolbar_preview/default", locals: { query: { "q" => "nobody" }, count: 0, total: 12, note: nil, disabled: false })

  def loading = render_with_template(template: "resource_toolbar_preview/default", locals: { query: { "q" => "mar" }, count: 12, total: 12, note: nil, disabled: false })

  def error = render_with_template(template: "resource_toolbar_preview/default", locals: { query: {}, count: 15, total: 15, note: "The plan limit of people was reached.", disabled: true })
end
