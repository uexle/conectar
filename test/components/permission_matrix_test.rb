require "test_helper"

class PermissionMatrixTest < ViewComponent::TestCase
  PROJECTS = PermissionMatrixPreview::PROJECTS
  TABLES = PermissionMatrixPreview::TABLES

  def render_matrix(matrix = {}, **options)
    render_inline PermissionMatrix.new(matrix:, projects: PROJECTS, tables: TABLES, **options)
  end

  test "General first, then the all projects card and one card per project, one open at a time" do
    render_matrix
    assert_equal %w[ *general * clinic store ], page.all("section[data-card]", visible: :all).map { |section| section["data-card"] }
    assert_equal %w[ *general ], page.all("section[data-card][data-open=true]", visible: :all).map { |section| section["data-card"] }
    assert_selector "section[data-card='*general'] [data-permission-matrix-target=profileLabel]", text: "No access", visible: :all
    assert_selector "section[data-card='*general'][data-general=true]"
    assert_selector "section[data-card=clinic] h3", text: "Clinic"
    assert_selector "section[data-card='*'] h3", text: "All projects"

    render_matrix({ [ "store", "orders" ] => { actions: %w[ read ], scope: "all" } })
    assert_equal %w[ store ], page.all("section[data-card][data-open=true]", visible: :all).map { |section| section["data-card"] }
  end

  test "profiles are deduced from the saved rows" do
    render_matrix(
      { [ "clinic", "patients" ] => { actions: %w[ read create update delete ], scope: "own" },
        [ "clinic", "rooms" ] => { actions: %w[ read ], scope: "all" },
        [ "store", "orders" ] => { actions: %w[ read ], scope: "all" } }
    )
    assert_selector "section[data-card=clinic][data-profile=own]"
    assert_selector "section[data-card=store][data-profile=read]"
    assert_selector "section[data-card='*'][data-profile=none]"
  end

  test "a project wildcard shows every row of its card as given and the card as administered" do
    render_matrix({ [ "clinic", "*" ] => { actions: %w[ read create update delete ], scope: "all" } })
    assert_selector "section[data-card=clinic][data-profile=admin]"
    assert_selector "section[data-card=clinic] input[type=checkbox][name='permissions[clinic][patients][actions][]'][checked]", count: 4
    assert_selector "section[data-card=clinic] input[type=checkbox][name='permissions[clinic][schema][actions][]'][checked]", count: 4
  end

  test "rows that fit no profile are custom" do
    render_matrix({ [ "clinic", "patients" ] => { actions: %w[ read update ], scope: "all" } })
    assert_selector "section[data-card=clinic][data-profile='']"
    assert_selector "section[data-card=clinic] [data-permission-matrix-target=profileLabel]", text: "Custom", visible: :all
    assert_selector "section[data-card=clinic] input[type=radio][name='profile[clinic]'][value=custom][checked]", visible: :all
  end

  test "the profile control never posts: its name is not under permissions" do
    render_matrix
    assert_selector "input[type=radio][name='profile[clinic]']", count: 6, visible: :all
    assert_no_selector "input[type=radio][name^='permissions'][name*='profile']", visible: :all
    assert_selector "[data-action='change->permission-matrix#choose'] input[type=radio][name='profile[clinic]']", count: 6, visible: :all
  end

  test "tables with an owner offer the scope, the others read all" do
    render_matrix
    assert_selector "section[data-card=clinic] tr[data-key=patients][data-scoped=true] input[type=radio][name='permissions[clinic][patients][scope]']", count: 2, visible: :all
    assert_no_selector "section[data-card=clinic] tr[data-key=rooms] input[name='permissions[clinic][rooms][scope]'][type=radio]", visible: :all
    assert_selector "section[data-card=clinic] tr[data-key=rooms] input[type=hidden][name='permissions[clinic][rooms][scope]'][value=all]", visible: :all
  end

  test "General offers the actions each resource has and the scope of the scoped ones" do
    render_matrix
    assert_selector "input[type=checkbox][name='permissions[*][users][actions][]']", count: 4
    assert_selector "input[type=checkbox][name='permissions[*][emails][actions][]']", count: 1
    assert_selector "input[type=checkbox][name='permissions[*][settings][actions][]']", count: 2
    assert_selector "input[type=radio][name='permissions[*][users][scope]']", count: 2, visible: :all
    assert_no_selector "input[type=radio][name='permissions[*][projects][scope]']", visible: :all
    assert_no_selector "input[name='permissions[*][*][actions][]']", visible: :all
  end

  test "General calls own the same group, without a reach text, and the scope control follows the actions" do
    render_matrix({ [ "*", "groups" ] => { actions: %w[ read ], scope: "all" } })
    assert_no_selector "[data-reach]", visible: :all
    %w[ users groups roles ].each do |key|
      assert_selector "tr[data-key=#{key}] label", text: "Same group", visible: :all
    end
    assert_selector "section[data-card=clinic] tr[data-key=patients] label", text: "Their own", visible: :all
    assert_selector "tr[data-key=users] [data-permission-matrix-target=scope][hidden]", visible: :all
    assert_no_selector "tr[data-key=groups] [data-permission-matrix-target=scope][hidden]", visible: :all
  end

  test "the all projects hint covers only the tables that exist today" do
    render_matrix
    assert_text "Applies to the tables that exist today in any project."
  end

  test "locked shows every box as the role has them, off, with one notice and no way to edit" do
    render_inline PermissionMatrix.new(matrix: { [ "*", "*" ] => { actions: %w[ read create update delete ], scope: "all" } },
      projects: PROJECTS, tables: TABLES, locked: true)
    assert_text "access to everything in the environment", count: 1
    assert_selector "section[data-card=clinic][data-profile=admin]"
    assert_selector "section[data-card='*'][data-profile=admin]"
    assert_no_selector "input[type=checkbox]:not([disabled])", visible: :all
    assert_selector "section[data-card=clinic] input[type=checkbox][name='permissions[clinic][patients][actions][]'][checked]", count: 4, visible: :all
    assert_selector "section[data-card='*general'] input[type=checkbox][name='permissions[*][users][actions][]'][checked]", count: 4, visible: :all
    assert_no_selector "button", text: "Edit"
  end

  test "narrow rows: each action is a toggle with its name and the scoped rows get a bare Which select that is never posted" do
    render_matrix({ [ "clinic", "patients" ] => { actions: %w[ read ], scope: "own" } })
    row = "section[data-card=clinic] tr[data-key=patients]"
    assert_selector "#{row} label:has(input[type=checkbox][value=read][checked])", text: "See", visible: :all
    assert_selector "#{row} label input[type=checkbox]", count: 4, visible: :all
    assert_selector "#{row} select[data-scope-pick][name='scope_pick[clinic][patients]'][aria-label='Which records of Patients'] option[value=own][selected]", visible: :all
    assert_no_selector "select[name^='permissions']", visible: :all
    assert_no_selector "section[data-card=clinic] tr[data-key=rooms] select", visible: :all
    assert_equal 1, page.all("input[type=radio][name='permissions[clinic][patients][scope]'][checked]", visible: :all).size
  end

  test "narrow headers: a bare profile select that is never posted and a whole-header opener on each card" do
    render_matrix
    assert_selector "section[data-card=clinic] select[data-profile-pick][name='profile_pick[clinic]'][data-action='change->permission-matrix#choose'] option", count: 6, visible: :all
    assert_no_selector "section[data-card='*general'] select[data-profile-pick]", visible: :all
    assert_selector "section[data-card=clinic] button[data-opener][data-card=clinic][aria-label='Clinic: Give access']", visible: :all
    assert_selector "section[data-card=clinic] p[data-permission-matrix-target=profileLabel]", text: "No access", visible: :all
  end

  test "the role in sentences sits above the cards with the badge, the projects it misses last" do
    summary = Authorization::AccessSummary::Block
    stub = Struct.new(:blocks).new([ summary.new(reach: "*", label: "Acme", sentences: [ "Sees people in the same group." ], via: [], hidden: 0),
                                     summary.new(reach: "clinic", label: "Clinic", sentences: [ "Sees everything" ], via: [], hidden: 0) ])
    render_matrix(summary: stub, outside: [ "Store" ], summary_url: "/roles/1/summary")
    assert_selector "[data-matrix-summary][data-url='/roles/1/summary'] turbo-frame#role_summary",
      text: "Sees people in the same group. Clinic: Sees everything. No access in Store."
    assert_selector "[data-matrix-summary] [data-permission-matrix-target=badge] [data-badge-info]"
    assert_selector "[data-matrix-summary] [data-badge-count]", visible: :all
    assert_no_selector "[data-matrix-summary] mark"

    render_matrix(summary: Struct.new(:blocks).new([]))
    assert_selector "[data-matrix-summary]", text: "No permissions yet."
    render_matrix
    assert_no_selector "[data-matrix-summary]"
  end

  test "platform is General alone, without scope or profiles" do
    render_inline PermissionMatrix.new(matrix: {}, kind: :platform)
    assert_selector "section[data-card]", count: 1
    assert_no_selector "input[type=radio]", visible: :all
    assert_no_selector "select", visible: :all
    assert_selector "input[type=checkbox][name='permissions[*][organizations][actions][]']", count: 4, visible: :all
  end

  test "names API access in both locales" do
    { "pt-BR" => "Acesso à API", "en" => "API access" }.each do |locale, label|
      I18n.with_locale(locale) do
        render_matrix
        assert_selector "tr[data-key=api]", text: label
      end
    end
  end

  test "previews render" do
    render_preview :default, from: PermissionMatrixPreview
    assert_selector "section[data-card]", count: 4
    @page = nil
    render_preview :platform, from: PermissionMatrixPreview
    assert_selector "section[data-card]", count: 1
  end
end
