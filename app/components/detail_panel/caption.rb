# Supporting text beneath a section heading.
class DetailPanel::Caption < ViewComponent::Base
  def initialize(text:)
    @text = text
  end

  def call = tag.p(@text, class: "text-ui-caption text-ui-text-3")
end
