# The project's tables as a diagram: one card per model (junctions included), its fields, and a line
# from each relation to the table it points to. The layout is worked out here on every render and
# never saved: a table goes one column right of the tables it points to, the ones with no relation at
# all sit in a grid after them. schema-canvas pans, zooms and drags the cards on the screen only, and
# draws the lines again from the cards it sees. Each card is a link to its table; on a table's own
# page its fields open in the inspector beside the canvas.
class SchemaCanvas < ViewComponent::Base
  WIDTH = 224
  HEADER = 36
  ROW = 24
  GAP_X = 80
  GAP_Y = 32
  MARGIN_X = 32
  MARGIN_Y = 72
  GRID_COLUMNS = 3
  MAX_ROWS = 10

  Card = Data.define(:model, :rows, :more, :x, :y) do
    def height = HEADER + ([ rows.size + (more.positive? ? 1 : 0), 1 ].max * ROW) + 8
    def right = x + WIDTH
    def row_center(index) = y + HEADER + 4 + (index * ROW) + (ROW / 2)
  end

  Edge = Data.define(:from, :row, :to)

  # Beside the zoom: New table, on the catalog.
  renders_one :action

  def initialize(models:, project:, selected: nil, field: nil, link_data: {})
    @models = models.sort_by { |model| [ model.name.downcase, model.id ] }
    @project = project
    @selected = selected
    @field = field
    @link_data = link_data
  end

  # On a table's page the toolbar shows icons only; the catalog spells them out.
  def compact? = @selected.present?

  def cards = layout.first

  def edges = layout.last

  def width = (cards.map(&:right).max || 0) + MARGIN_X

  def height = (cards.map { |card| card.y + card.height }.max || 0) + MARGIN_Y

  # Orthogonal: out of the source's side facing the target, along the gap, into the target's header.
  def path(edge)
    source, target = card_for(edge.from), card_for(edge.to)
    y1, y2 = source.row_center(edge.row), target.y + (HEADER / 2)
    if source == target
      "M#{source.right} #{y1} H#{source.right + 20} V#{y2} H#{source.right}"
    elsif target.right <= source.x
      mid = (target.right + source.x) / 2
      "M#{source.x} #{y1} H#{mid} V#{y2} H#{target.right}"
    elsif target.x >= source.right
      mid = (source.right + target.x) / 2
      "M#{source.right} #{y1} H#{mid} V#{y2} H#{target.x}"
    else
      out = [ source.right, target.right ].max + 24
      "M#{source.right} #{y1} H#{out} V#{y2} H#{target.right}"
    end
  end

  # Where each card sits, in the page's first paint: a full load paints before the scripts run, and
  # without it every card would wait at the top left corner, under the toolbar, for schema-canvas.
  # The CSP drops an inline style="", so it goes in a <style> with the request's nonce; schema-canvas
  # still places them (moved cards, and a Turbo visit, whose nonce the page's CSP may not know).
  def placement
    rules = [ "#schema-canvas-world{width:#{width.to_i}px;height:#{height.to_i}px}" ]
    cards.each { |card| rules << "#schema-card-#{card.model.id.to_i}{left:#{card.x.to_i}px;top:#{card.y.to_i}px}" }
    rules.join.html_safe # integers only
  end

  def end_point(edge)
    source, target = card_for(edge.from), card_for(edge.to)
    x = target.x >= source.right && source != target ? target.x : target.right
    [ x, target.y + (HEADER / 2) ]
  end

  private

  def selected?(model) = @selected&.id == model.id

  def model_url(model) = helpers.tenant_model_path(@project, model)

  def field_url(attribute) = helpers.tenant_model_path(@project, @selected, field: attribute.id)

  def card_for(id) = cards.find { |card| card.model.id == id }

  def kind_label(attribute)
    return t("model_builder.kinds.#{attribute.kind}") unless attribute.kind == "relation"

    target = attribute.related_model&.name
    attribute.n_to_n? ? t("schema_canvas.n_to_n", table: target) : t("schema_canvas.points_to", table: target)
  end

  # Independent of the badge: a junction can wait for its publication too. A draft waits as a whole.
  def pending?(model) = model.published_at.present? && model.unpublished_changes?

  def badge(model)
    return :junction if model.junction?

    :draft if model.published_at.blank?
  end

  def card_classes(model)
    border = model.junction? ? "border-dashed border-ui-border-strong" : "border-ui-border"
    ring = selected?(model) ? "ring-2 ring-ui-accent shadow-ui-2" : "shadow-ui-1"
    "absolute w-56 rounded-ui-lg border bg-ui-surface text-ui-cell #{border} #{ring} " \
      "has-[a:focus-visible]:ring-2 has-[a:focus-visible]:ring-ui-accent data-dragging:shadow-ui-2 data-dragging:cursor-grabbing"
  end

  def rows_of(model) = model.model_attributes.select(&:persisted?)

  # The relations drawn: many-to-one and one-to-one, a junction's two ends among them. A many-to-many
  # field is a row on its table, and its line comes from the junction.
  def relation?(attribute)
    attribute.kind == "relation" && !attribute.n_to_n? && attribute.related_model_id.present?
  end

  def layout
    @layout ||= begin
      ids = @models.to_set(&:id)
      edges = @models.flat_map { |model|
        rows_of(model).first(MAX_ROWS).each_with_index.filter_map { |attribute, index|
          Edge.new(from: model.id, row: index, to: attribute.related_model_id) if relation?(attribute) && ids.include?(attribute.related_model_id)
        }
      }
      [ place(edges), edges ]
    end
  end

  def place(edges)
    targets = edges.group_by(&:from).transform_values { |list| list.map(&:to).uniq - [ list.first.from ] }
    linked = edges.flat_map { |edge| [ edge.from, edge.to ] }.to_set
    ranks = {}
    @models.each { |model| rank(model.id, targets, ranks, Set.new) }

    cards = {}
    x = MARGIN_X
    @models.select { |model| linked.include?(model.id) }.group_by { |model| ranks[model.id] }.sort.each do |_, column|
      y = MARGIN_Y
      column.sort_by { |model| [ barycenter(model, targets, cards), model.name.downcase, model.id ] }.each do |model|
        cards[model.id] = card(model, x, y)
        y += cards[model.id].height + GAP_Y
      end
      x += WIDTH + GAP_X
    end

    y = MARGIN_Y
    @models.reject { |model| linked.include?(model.id) }.each_slice(GRID_COLUMNS) do |row|
      placed = row.each_with_index.map { |model, index| cards[model.id] = card(model, x + (index * (WIDTH + GAP_X)), y) }
      y += placed.map(&:height).max + GAP_Y
    end
    cards.values
  end

  # Longest chain of tables it points to; a cycle stops where it closes.
  def rank(id, targets, ranks, path)
    return ranks[id] if ranks.key?(id)
    return 0 if path.include?(id)

    path << id
    value = targets.fetch(id, []).map { |target| rank(target, targets, ranks, path) + 1 }.max || 0
    path.delete(id)
    ranks[id] = value
  end

  # Next to the tables it points to, already placed in the columns on the left.
  def barycenter(model, targets, cards)
    placed = targets.fetch(model.id, []).filter_map { |id| cards[id] }
    return 0 if placed.empty?

    placed.sum { |card| card.y + (HEADER / 2) } / placed.size.to_f
  end

  def card(model, x, y)
    rows = rows_of(model)
    Card.new(model:, rows: rows.first(MAX_ROWS), more: [ rows.size - MAX_ROWS, 0 ].max, x:, y:)
  end
end
