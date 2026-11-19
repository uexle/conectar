# The Publication block of a project's home: the model whose publication is running or failed, in one
# sentence with the tone of Ui::Status, and its actions (See in Structure, Try again) as content, on
# the right from `sm` and under the sentence below it.
class Home::Publication < Ui::Base
  ROOT = "flex flex-wrap items-center gap-x-3 gap-y-3 rounded-ui-lg border border-ui-border bg-ui-surface px-4 py-3 font-ui sm:flex-nowrap"

  def initialize(title:, text:, tone: :neutral, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title" if title.blank?

    @title = title
    @text = text.presence
    @tone = choice!(:tone, tone, Ui::Status::TONES.keys)
  end
end
