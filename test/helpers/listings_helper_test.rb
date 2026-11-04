require "test_helper"

class ListingsHelperTest < ActionView::TestCase
  test "listing icons exist as phosphor regular files" do
    %w[ magnifying-glass funnel plus eye pencil-simple trash dots-three-vertical ].each do |name|
      path = Rails.root.join("app/assets/svg/icons/phosphor/regular/#{name}.svg")
      assert path.file?, "#{name} is missing at #{path}"
    end
  end

  test "page and toolbar button classes stay neutral without btn-outline" do
    disabled = listings_page_button_class(disabled: true)
    assert_includes disabled, "bg-base-100"
    assert_not_includes disabled, "btn-disabled"

    idle = listings_control_button_class(active: false, square: true)
    assert_includes idle, "bg-base-200"
    assert_not_includes idle, "btn-outline"

    action = listings_row_action_class
    assert_includes action, "bg-base-200"
    assert_not_includes action, "btn-outline"

    row = listings_row_class
    assert_includes row, "bg-base-100"
    assert_includes row, "color-mix"
    assert_not_includes row, "group"
    assert_includes listings_row_class(clickable: true), "cursor-pointer"
  end

  test "listings_cell paints a formable enumeration from listed_by types" do
    listing = Formable::Table.for(Platform::MailDelivery, {})
    html = listings_cell(listing, Platform::MailDelivery.new(status: "sent"), "status")

    assert_includes html, "badge-soft"
    assert_includes html, "badge-success"
    assert_includes html, "Sent"
  end

  test "enum_badge_class covers catalog tones including highlight and graphite" do
    assert_equal "badge-ghost", enum_badge_class("ghost")
    assert_equal "badge-soft badge-neutral", enum_badge_class("neutral")
    assert_equal "badge-soft badge-primary", enum_badge_class("primary")
  end

  test "listings_cell paints an enumeration with its catalog color" do
    listing = Struct.new(:model_class).new(Class.new {
      def self.catalog_rule_for(_column)
        { kind: "enumeration", enum_colors: { "open" => "success" } }
      end
    })
    html = listings_cell(listing, Struct.new(:status).new("open"), "status")

    assert_includes html, "badge-soft"
    assert_includes html, "badge-success"
    assert_includes html, "open"
  end

  test "listings_cell formats a value by its kind, a relation by its name and empty as a dash" do
    listing = Struct.new(:model_class).new(Class.new {
      def self.catalog_rule_for(column)
        { kind: { "id" => "integer", "name" => "text", "created_by" => "relation" }.fetch(column) }
      end
    })
    creator = Platform::User.new(first_name: "Ana", last_name: "Lima")
    record = Platform::Organization.new(id: 1042, name: "", created_by: creator)

    assert_equal "1,042", listings_cell(listing, record, "id")
    assert_equal "—", listings_cell(listing, record, "name")
    assert_equal creator.name, listings_cell(listing, record, "created_by")
  end

  test "listings_cell clamps long text to two lines" do
    listing = Struct.new(:model_class).new(Class.new {
      def self.catalog_rule_for(_column) = { kind: "text" }
    })
    record = Struct.new(:title).new("a very long title that must wrap then truncate")
    html = listings_cell(listing, record, "title")

    assert_includes html, "line-clamp-2"
    assert_includes html, "max-w-48"
    assert_includes html, "a very long title that must wrap then truncate"
  end

  test "action column classes shrink to the buttons" do
    assert_includes listings_actions_header_class, "w-0"
    assert_includes listings_actions_header_class, "whitespace-nowrap"
    assert_includes listings_actions_cell_class, "w-0"
    assert_includes listings_actions_cell_class, "bg-inherit"
    assert_not_includes listings_actions_header_class, "sm:w-24"
  end

  test "listing column headers are small bold uppercase" do
    classes = listings_header_class.split

    assert_includes classes, "text-sm"
    assert_includes classes, "font-bold"
    assert_includes classes, "uppercase"
    assert_not_includes classes, "font-medium"
    assert_not_includes classes, "text-base"
  end

  test "listings_cell_class matches header emphasis on id" do
    listing = Struct.new(:model_class).new(Class.new)
    classes = listings_cell_class(listing, "id").split

    assert_includes classes, "text-sm"
    assert_includes classes, "font-bold"
    assert_includes classes, "uppercase"
    assert_equal listings_emphasis_class, listings_cell_class(listing, "id")
  end

  test "listings_cell_class right-aligns integer and decimal" do
    listing = Struct.new(:model_class).new(Class.new {
      def self.catalog_rule_for(column)
        {
          "amount" => { kind: "integer" },
          "price" => { kind: "decimal" },
          "title" => { kind: "text" },
          "flag" => { kind: "boolean" },
          "due" => { kind: "date" },
          "status" => { kind: "enumeration" },
          "photo" => { kind: "file" }
        }[column]
      end
    })

    assert_includes listings_cell_class(listing, "amount"), "text-end"
    assert_includes listings_cell_class(listing, "amount"), "tabular-nums"
    assert_includes listings_cell_class(listing, "price"), "text-end"
    assert_includes listings_cell_class(listing, "title"), "max-w-48"
    assert_includes listings_cell_class(listing, "title"), "whitespace-normal"
    assert_includes listings_cell_class(listing, "id"), "font-bold"
    assert_nil listings_cell_class(listing, "flag")
    assert_nil listings_cell_class(listing, "due")
    assert_nil listings_cell_class(listing, "status")
    assert_nil listings_cell_class(listing, "photo")
  end

  test "listings_path_with uses the index path from a member or create request" do
    {
      "update" => "3",
      "create" => nil,
      "index" => nil
    }.each do |action, id|
      request.path_parameters.replace(
        { controller: "tenant/records", action:, project_identifier: "abcdefghijkl", model_identifier: "notes" }.tap do |parameters|
          parameters[:id] = id if id
        end
      )

      href = listings_path_with(dir: "desc")

      assert_includes href, "dir=desc", action
      assert_match %r{/abcdefghijkl/notes\?}, href
      assert_no_match %r{/notes/3}, href
    end
  end

  test "listings_path_with uses the groups index from a member request" do
    request.path_parameters.replace(controller: "tenant_groups", action: "update", id: "9")

    href = listings_path_with(sort: "name")

    assert_includes href, "sort=name"
    assert_match %r{/groups\?}, href
    assert_no_match %r{/groups/9}, href
  end
end
