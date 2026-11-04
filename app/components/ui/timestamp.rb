module Ui
  # Server-rendered `<time>`: relative within 7 days, the locale's date beyond that. The absolute
  # time is always in `title`.
  class Timestamp < Base
    FORMATS = %i[relative absolute].freeze
    ROOT = "tabular-nums"

    def initialize(time:, format: :relative, **html)
      super(**html)
      @time = time&.in_time_zone
      @format = choice!(:format, format, FORMATS)
    end

    def render? = @time.present?

    private

    def absolute = helpers.l(@time)

    def visible
      return absolute if @format == :absolute

      now = Time.zone.now
      return helpers.l(@time.to_date) if (@time - now).abs > 7.days

      distance = helpers.distance_of_time_in_words(@time, now)
      t(@time <= now ? "ui.timestamp.past" : "ui.timestamp.future", distance: distance)
    end

    def time_attributes
      root_attributes(datetime: @time.iso8601, title: absolute, class: ROOT)
    end
  end
end
