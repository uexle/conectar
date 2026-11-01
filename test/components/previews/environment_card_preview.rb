# The ready environment at Início: the welcome of a just-created one and the shortcut it shrinks to.
class EnvironmentCardPreview < ViewComponent::Preview
  # Just created: address to copy, Open and the next steps.
  def welcome = card(:welcome)

  # After a few visits or days: name, status, Open and links.
  def compact = card(:compact)

  private

  def card(variant)
    organization = Platform::Organization.new(name: "Loja Aurora", slug: "lojaaurora", plan: "test", status: "success")
    render EnvironmentCard.new(organization:, origin: "https://lojaaurora.conectar.app", variant:)
  end
end
