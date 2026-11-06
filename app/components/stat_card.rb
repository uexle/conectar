class StatCard < Ui::Base
  def initialize(label:, count:, caption:, href:, tone:, **html)
    super(**html)
    @label = label
    @count = count
    @caption = caption
    @href = href
    @tone = choice!(:tone, tone, Ui::Status::TONES.keys)
  end

  private
  def status_tone = @count.zero? ? :neutral : @tone
end
