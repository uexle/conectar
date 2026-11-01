# The card of every sign-in screen. `default` shows the three headers side by side: the portal
# (title only), a tenant environment (initials, name, host in mono) and the admin (shield).
class AuthCardPreview < ViewComponent::Preview
  include Ui::PreviewDark

  def default = render_with_template(template: "auth_card_preview/default")

  # The minimum: a title and the body, no lede, alternatives or footer.
  def empty = render_with_template(template: "auth_card_preview/empty")

  # The form while it is sent: Turbo marks it aria-busy and the submit button shows its spinner.
  def loading = render_with_template(template: "auth_card_preview/loading")

  # A wrong password: the danger callout in the card.
  def error = render_with_template(template: "auth_card_preview/error")

  # Not applicable: the card itself is not interactive; this shows the default.
  def disabled = render_with_template(template: "auth_card_preview/default")

  # The `default` scenario inside a dark color-scheme block.
  def dark = render_dark("auth_card_preview/default")
end
