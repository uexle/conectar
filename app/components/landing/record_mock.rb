module Landing
  class RecordMock < ViewComponent::Base
    AVATAR = "grid size-6 shrink-0 place-items-center rounded-full bg-ui-muted text-ui-text-2"

    def initialize(history:)
      @history = history
    end

    private

    def order = @history ? OrderGrid::FEATURED_ORDER : OrderGrid::ORDERS.first
  end
end
