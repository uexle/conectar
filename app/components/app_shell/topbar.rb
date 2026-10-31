class AppShell
  # The bar above the page (P1): the trail on the left and, on the right and in this order, only what
  # the page hands over of presence, Data · Structure, API and theme. It has no generic slot on
  # purpose: an action of the page goes into the page, never up here. Below md it also opens the
  # navigation drawer.
  class Topbar < ViewComponent::Base
    renders_one :presence
    renders_one :modes
    renders_one :api
    renders_one :theme

    # trail: [ { label:, path: } ] ending in the current page; navigation: the Sidebar for the drawer.
    def initialize(trail:, navigation: nil)
      @trail = trail
      @navigation = navigation
    end

    private

    def tools? = presence? || modes? || api? || theme?
  end
end
