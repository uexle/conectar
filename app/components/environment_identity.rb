# Who the user's environment is: monogram, name, status and Open. It is the head of the ready card
# at Início and of the environment sheet, so both read as the same thing. `heading:` is the level
# of the name (h1 on the sheet, h2 inside a card); `address:` adds the host under the whole row and
# `open: false` leaves the button out. Open stays on this line, never beside an address, and never
# wraps under the name: a long name truncates instead (also on a narrow screen).
class EnvironmentIdentity < Ui::Base
  HEADINGS = {
    h1: "text-ui-page font-semibold text-ui-text",
    h2: "text-ui-section font-semibold text-ui-text"
  }.freeze
  TILE = "inline-flex size-10 shrink-0 items-center justify-center rounded-ui-lg bg-ui-muted font-ui text-ui-section font-semibold text-ui-text sm:size-12"

  def initialize(organization:, origin:, heading: :h2, address: false, open: true, open_id: nil, open_button_html: {}, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a ready organization" unless organization&.success?

    @organization = organization
    @origin = origin
    @heading = choice!(:heading, heading, HEADINGS.keys)
    @address = address
    @open = open
    @open_id = open_id
    @open_button_html = open_button_html
  end

  private

  def name = @organization.name

  def initial = name.strip.first.to_s.upcase

  def host = URI.parse(@origin).then { |uri| uri.port == uri.default_port ? uri.host : "#{uri.host}:#{uri.port}" }
end
