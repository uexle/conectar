# Running text of a DetailPanel section or dialog (the access summary, "no groups", a confirmation):
# 13 `text-2`, no card around it. A message that blocks an action is a Ui::Callout instead.
class DetailPanel::Note < ViewComponent::Base
  def initialize(text: nil)
    @text = text
  end

  def call = tag.p(@text || content, class: "text-ui-cell text-ui-text-2")
end
