# A resource beside its list (P6), inside RecordPanel::Frame (`width: :detail`, 480 px): the bar (↑ ↓,
# "Open in page", close), the header (avatar, title 20/600, a supporting line and the actions), the
# sections (14/600) and, last, the risky action with its reason when it is off. No RecordForm: the
# sections hold what the screen composes. `surface: :page` is the same sheet as the resource's own
# page: no bar links into the frame, the close goes back to the list. record-panel finds the panel,
# its title and its close through the data targets, as with RecordPanel.
class DetailPanel < ViewComponent::Base
  SURFACES = %i[ panel page ].freeze

  renders_one :actions
  renders_many :sections, DetailPanel::Section
  renders_one :danger_zone, DetailPanel::DangerZone

  def initialize(id:, title:, close_url:, subtitle: nil, avatar: nil, page_url: nil, surface: :panel, key: nil, previous_url: nil, next_url: nil, navigation: false, seal: nil)
    @seal = seal
    raise ArgumentError, "#{self.class.name} surface: is one of #{SURFACES.inspect}" unless SURFACES.include?(surface)

    @navigation = navigation
    @previous_url = previous_url
    @next_url = next_url
    @id = id
    @title = title
    @subtitle = subtitle
    @avatar = avatar
    @close_url = close_url
    @page_url = page_url
    @surface = surface
    @key = key || "detail-#{id}"
  end

  private

  def page? = @surface == :page

  def close_data = page? ? { record_panel_target: "close" } : { turbo_frame: RecordPanel::FRAME, turbo_action: "advance", record_panel_target: "close" }
end
