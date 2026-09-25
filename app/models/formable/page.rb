class Formable::Page
  DEFAULT_PER = 20

  def initialize(scope, page: 1, per: DEFAULT_PER)
    @per = per.to_i.positive? ? per.to_i : DEFAULT_PER
    requested = page.to_i
    @total = count_records(scope)
    @pages = [ (total.to_f / @per).ceil, 1 ].max
    @page = requested < 1 ? 1 : [ requested, @pages ].min
    @records = scope.offset((@page - 1) * @per).limit(@per)
  end

  attr_reader :records, :page, :per, :total, :pages

  def first_page? = page <= 1
  def last_page? = page >= pages
  def empty? = total.zero?

  def from
    return 0 if empty?

    ((page - 1) * per) + 1
  end

  def to
    [ page * per, total ].min
  end

  def page_numbers
    return (1..pages).to_a if pages <= 7

    window = ((page - 2)..(page + 2)).to_a.select { |number| number.between?(1, pages) }
    numbers = [ 1, *window, pages ]
    numbers.uniq.sort
  end

  private
  def count_records(scope)
    scope.except(:select, :includes, :preload, :eager_load, :order, :limit, :offset).count
  end
end
