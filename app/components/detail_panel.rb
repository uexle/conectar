# A resource beside its list (P6), inside RecordPanel::Frame (`width: :detail`, 480 px): the bar (the
# kind in a mono kicker on the left; ↑ ↓, "Open in page" and close on the right), the header (avatar, title 20/600, a supporting line and the actions), the
# sections (14/600) and, last, the risky action with its reason when it is off. No RecordForm: the
# sections hold what the screen composes. `surface: :page` is the same sheet as the resource's own
# page: no bar links into the frame, the close goes back to the list. record-panel finds the panel,
# its title and its close through the data targets, as with RecordPanel.
class DetailPanel < ViewComponent::Base
  SURFACES = %i[ panel page ].freeze
  # What the bar's kicker names (detail_panel.kinds).
  KINDS = %i[ person group project event organization role ].freeze

  renders_one :actions
  renders_many :sections, DetailPanel::Section
  renders_one :danger_zone, DetailPanel::DangerZone

  def initialize(id:, title:, kind:, close_url:, subtitle: nil, avatar: nil, page_url: nil, surface: :panel, key: nil, previous_url: nil, next_url: nil, navigation: false, seal: nil)
    @seal = seal
    raise ArgumentError, "#{self.class.name} surface: is one of #{SURFACES.inspect}" unless SURFACES.include?(surface)
    raise ArgumentError, "#{self.class.name} kind: is one of #{KINDS.inspect}" unless KINDS.include?(kind)

    @kind = kind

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

  # More than one section reads as tabs (links to `?section=`, no JS) where AppShell::TABS says: on
  # its own page below xl, in the panel while it takes the screen (below lg). The first one, or the one
  # the URL names, is shown and the others wait behind their tab.
  def before_render
    sections.each { |section| section.surface = @surface }
    return if sections.size < 2
    raise ArgumentError, "#{self.class.name}: each section needs a key: once there are tabs" if sections.any? { |section| section.key.blank? }

    @current = sections.find { |section| section.key == helpers.params[:section] } || sections.first
    sections.each do |section|
      section.tab = section.equal?(@current) ? :current : :other
    end
  end

  private

  def page? = @surface == :page

  def columns? = page? && @kind != :role

  def page_sections = sections.map { |section| { id: section.anchor_id, label: section.title } }

  def tabbed? = @current.present?

  def kicker = t("detail_panel.kinds.#{@kind}")

  def danger_tab = sections.find { |section| section.key == "details" } || sections.last

  def tab_data = page? ? {} : { turbo_frame: RecordPanel::FRAME, turbo_action: "advance" }

  def close_data = page? ? { record_panel_target: "close" } : { turbo_frame: RecordPanel::FRAME, turbo_action: "advance", record_panel_target: "close" }
end
