require "test_helper"

class PermissionMatrixTest < ViewComponent::TestCase
  PROJECTS = PermissionMatrixPreview::PROJECTS
  TABLES = PermissionMatrixPreview::TABLES

  def render_matrix(matrix = {}, **options)
    render_inline PermissionMatrix.new(matrix:, projects: PROJECTS, tables: TABLES, **options)
  end

  test "one card per project, the all projects card and General last" do
    render_matrix
    assert_equal %w[ clinic store * *general ], page.all("section[data-card]").map { |section| section["data-card"] }
    assert_selector "section[data-card='*general'][data-general=true]"
    assert_selector "section[data-card=clinic] h3", text: "Clinic"
    assert_selector "section[data-card='*'] h3", text: "All projects"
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
    assert_selector "section[data-card=clinic] [data-permission-matrix-target=profileLabel]", text: "Custom"
  end

  test "the profile control never posts: its name is not under permissions" do
    render_matrix
    assert_selector "input[type=radio][name='profile[clinic]']", count: 5, visible: :all
    assert_no_selector "input[type=radio][name^='permissions'][name*='profile']", visible: :all
    assert_selector "[data-action='change->permission-matrix#choose'] input[type=radio][name='profile[clinic]']", count: 5, visible: :all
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

  test "General always says what their own means and the scope control follows the actions" do
    render_matrix({ [ "*", "groups" ] => { actions: %w[ read ], scope: "all" } })
    assert_selector "tr[data-key=users] [data-reach]", text: "Their own = people in their groups"
    assert_selector "tr[data-key=groups] [data-reach]", text: "Their own = groups they belong to"
    assert_selector "tr[data-key=roles] [data-reach]", text: "Their own = roles of their groups"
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

  test "platform is General alone, without scope or profiles" do
    render_inline PermissionMatrix.new(matrix: {}, kind: :platform)
    assert_selector "section[data-card]", count: 1
    assert_no_selector "input[type=radio]", visible: :all
    assert_selector "input[type=checkbox][name='permissions[*][organizations][actions][]']", count: 4, visible: :all
  end

  test "previews render" do
    render_preview :default, from: PermissionMatrixPreview
    assert_selector "section[data-card]", count: 4
    @page = nil
    render_preview :platform, from: PermissionMatrixPreview
    assert_selector "section[data-card]", count: 1
  end
end
