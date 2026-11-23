# An immutable identifier with its copy control and, when given, its supporting explanation.
class DetailPanel::Identifier < ViewComponent::Base
  def initialize(label:, value:, hint: nil, copy_button_html: {})
    @label, @value, @hint = label, value, hint
    @copy_button_html = copy_button_html
  end

  def call
    tag.div(class: "flex flex-col gap-1.5 font-ui") do
      safe_join([ tag.span(@label, class: "text-ui-cell text-ui-text-2"),
        render(Ui::CopyField.new(value: @value, label: @label, button_html: @copy_button_html)),
        (tag.p(@hint, class: "text-ui-caption text-ui-text-3") if @hint) ].compact)
    end
  end
end
