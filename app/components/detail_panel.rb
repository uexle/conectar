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

  # Below `sm`, more than one section reads as tabs (links to `?section=`, no JS): the first one, or
  # the one the URL names, is shown and the others wait behind their tab.
  def before_render
    return if sections.size < 2
    raise ArgumentError, "#{self.class.name}: each section needs a key: once there are tabs" if sections.any? { |section| section.key.blank? }

    @current = sections.find { |section| section.key == helpers.params[:section] } || sections.first
    sections.each { |section| section.tab = section.equal?(@current) ? :current : :other }
  end

  private

  def page? = @surface == :page

  def tabbed? = @current.present?

  def danger_tab = sections.find { |section| section.key == "details" } || sections.last

  def section_url(section)
    query = helpers.request.query_parameters.merge("section" => section.key)
    "#{helpers.request.path}?#{query.to_query}"
  end

  def tab_data = page? ? {} : { turbo_frame: RecordPanel::FRAME, turbo_action: "advance" }

  def close_data = page? ? { record_panel_target: "close" } : { turbo_frame: RecordPanel::FRAME, turbo_action: "advance", record_panel_target: "close" }
end
