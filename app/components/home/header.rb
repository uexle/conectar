# The top of a home: an optional kicker (with `identifier:`, a code after it in its own case), the greeting as the page title, one line on what the page is
# for, and a field-like button that opens the command palette (it needs AppShell's `command-palette`
# controller around it). Shared by the homes of the environment, the project and the admin.
class Home::Header < Ui::Base
  KICKER = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
  SEARCH = "flex h-11 w-full cursor-pointer items-center gap-2 rounded-ui-md border border-ui-border bg-ui-surface px-3 text-left " \
           "text-ui-body text-ui-text-3 transition-colors duration-[120ms] ease-ui hover:bg-ui-muted sm:h-8 sm:w-72 #{FOCUS_RING}"

  def initialize(title:, description: nil, kicker: nil, identifier: nil, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title" if title.blank?

    @title = title
    @description = description.presence
    @kicker = kicker.presence
    @identifier = identifier.presence
  end
end
