require "test_helper"

class Authorization::AccessSummaryTest < ActiveSupport::TestCase
  Permission = Struct.new(:project, :resource, :action, :scope, keyword_init: true)
  Role = Struct.new(:permissions)
  Group = Struct.new(:id, :name, :roles)

  test "one block per reach, the environment first, with sentences and the groups that grant them" do
    crew = group(1, "Crew", [ perm("*", "users", "read", "all"), perm("*", "groups", "read", "all"), perm("store", "schema", "manage", "all") ])
    members = group(2, "Members", [ perm("*", "users", "update", "own") ])

    summary = Authorization::AccessSummary.new(groups: [ crew, members ], environment: "Acme", projects: { "store" => "Store" })

    acme, store = summary.blocks
    assert_equal [ "*", "General access in Acme" ], [ acme.reach, acme.label ]
    assert_equal [ "See groups and people", "Edit their own people" ], acme.sentences
    assert_equal [ "Crew", "Members" ], acme.via
    assert_equal [ "store", "Store" ], [ store.reach, store.label ]
    assert_equal [ "See, create, edit, and remove tables" ], store.sentences
    assert_equal [ "Crew" ], store.via
  end

  test "a wider grant of the same action wins over the own one" do
    summary = Authorization::AccessSummary.new(groups: [ group(1, "A", [ perm("*", "users", "read", "all"), perm("*", "users", "read", "own") ]) ], environment: "Acme")

    assert_equal [ "See people" ], summary.blocks.first.sentences
  end

  test "names only the groups the viewer reads and counts the others" do
    groups = [ group(1, "Crew", [ perm("*", "users", "read", "all") ]), group(2, "Vault", [ perm("*", "users", "read", "all") ]) ]

    block = Authorization::AccessSummary.new(groups:, environment: "Acme", readable: [ 1 ]).blocks.first

    assert_equal [ "Crew" ], block.via
    assert_equal 1, block.hidden
  end

  test "is empty without permissions" do
    assert Authorization::AccessSummary.new(groups: [ group(1, "Empty", []) ], environment: "Acme").empty?
  end

  test "for_permissions reads rows that no group carries and names no group" do
    summary = Authorization::AccessSummary.for_permissions([
      perm("*", "users", "read", "own"), perm("clinic", "patients", "manage", "all")
    ], environment: "Acme")

    assert_equal %w[ * clinic ], summary.blocks.map(&:reach)
    assert_empty summary.blocks.flat_map(&:via)
    assert_equal 0, summary.blocks.sum(&:hidden)
    assert_equal [ "See their own people" ], summary.blocks.first.sentences
  end

  test "for_permissions is empty without rows" do
    assert Authorization::AccessSummary.for_permissions([], environment: "Acme").empty?
  end

  private
  def perm(project, resource, action, scope) = Permission.new(project:, resource:, action:, scope:)

  def group(id, name, permissions) = Group.new(id, name, [ Role.new(permissions) ])
end
