# The shared reading page: one scroll, with sticky navigation and context beside the content at xl.
class PageColumns < Ui::Base
  # `relative`: what is positioned inside (an sr-only input) scrolls here instead of stretching the document.
  ROOT = "relative min-h-0 flex-1 overflow-y-auto font-ui text-ui-text"
  # `justify-evenly` shares what is left over; the side padding and the gap keep the same 24 px floor. The
  # columns are AppShell::ASIDE (260) and AppShell::READING (720).
  COLUMNS = "grid min-h-full grid-cols-1 px-4 sm:px-6 xl:grid-cols-[260px_minmax(0,720px)_260px] xl:justify-evenly xl:gap-x-6"
  CONTENT = "col-start-1 mx-auto flex w-full min-w-0 #{AppShell::READING} flex-col gap-6 py-6 xl:col-start-2"
  LINK = "rounded-ui-md px-2.5 py-1.5 text-ui-body text-ui-text-2 no-underline transition-colors duration-[200ms] ease-ui " \
         "hover:bg-ui-muted hover:text-ui-text aria-[current=location]:bg-ui-muted aria-[current=location]:text-ui-text #{FOCUS_RING}"

  # The sidebar's section kicker, so the navigation reads as "where you are in this page".
  KICKER = "px-2.5 pb-1 font-ui-mono text-ui-kicker uppercase tracking-widest text-ui-text-3"

  renders_one :rail

  def initialize(nav_label:, sections:, **html)
    super(**html)
    @nav_label = nav_label
    @sections = sections
  end

  private

  def layout_attributes
    root_attributes(data: { controller: "settings-nav", action: "scroll->settings-nav#sync resize@window->settings-nav#sync turbo:morph@document->settings-nav#sync" }, class: ROOT)
  end
end
