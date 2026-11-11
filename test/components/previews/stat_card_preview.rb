class StatCardPreview < ViewComponent::Preview
  def tones
    cards = [
      StatCard.new(label: "Environments with errors", count: 2, caption: "Oldest: 3 hours ago", href: "#errors", tone: :danger),
      StatCard.new(label: "Queued or creating", count: 3, caption: "Live", href: "#queue", tone: :accent),
      StatCard.new(label: "Failed emails", count: 4, caption: "In the last 24 hours", href: "#emails", tone: :warning),
      StatCard.new(label: "New sign-ups", count: 5, caption: "In the last 7 days", href: "#sign-ups", tone: :neutral),
      StatCard.new(label: "Environments with errors", count: 0, caption: "None", href: "#zero", tone: :danger)
    ]

    render_with_template(locals: { cards: })
  end
end
