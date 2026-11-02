# The context column; it shows only from 1440 px up, so the preview needs a wide viewport.
class ContextRailPreview < ViewComponent::Preview
  def default = render_with_template

  def empty = render(ContextRail.new(label: "Context", shortcuts_title: "Shortcuts", shortcuts: [ { keys: "⌘ K", label: "search or go to" } ]))

  def loading = render_with_template

  def error = render_with_template
end
