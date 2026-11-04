# Under a collection: which records of how many the page shows, and the pages.
class Collection::Footer < ViewComponent::Base
  def initialize(page:, url:)
    @page = page
    @url = url
  end

  def render? = !@page.empty?

  def call
    tag.div(class: "flex min-h-11 shrink-0 items-center justify-between gap-3 border-t border-ui-border px-4 md:px-6 font-ui text-ui-caption text-ui-text-2") do
      safe_join([
        tag.p(t("collection.footer.range", from: number_with_delimiter(@page.from), to: number_with_delimiter(@page.to), total: number_with_delimiter(@page.total)), class: "tabular-nums"),
        render(Ui::Pagination.new(page: @page.page, pages: @page.pages, url: ->(number) { @url.call(page: (number if number > 1)) }))
      ])
    end
  end
end
