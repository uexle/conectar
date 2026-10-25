require "test_helper"

class Organizations::AttributeKindTest < ActiveSupport::TestCase
  NAMES = %w[ text integer decimal boolean date datetime enumeration file relation ].freeze

  test "lists the kind names in registry order" do
    assert_equal NAMES, Organizations::AttributeKind.names
  end

  test "fetches each kind by string or symbol" do
    NAMES.each do |name|
      kind = Organizations::AttributeKind.fetch(name)

      assert_instance_of "Organizations::AttributeKind::#{name.camelize}".constantize, kind
      assert_equal name, kind.name
      assert_same kind, Organizations::AttributeKind.fetch(name.to_sym)
    end
  end

  test "keeps the Ruby blank? and present? working on every kind" do
    NAMES.each do |name|
      kind = Organizations::AttributeKind.fetch(name)

      assert_not kind.blank?
      assert kind.present?
      assert_same kind, kind.presence
    end
  end

  test "only text, integer, enumeration and date can name a record" do
    named = NAMES.select { |name| Organizations::AttributeKind.fetch(name).display_field? }

    assert_equal %w[ text integer date enumeration ], named
  end

  test "raises KeyError for an unknown kind" do
    assert_raises(KeyError) { Organizations::AttributeKind.fetch("x") }
    assert_raises(KeyError) { Organizations::AttributeKind.fetch(nil) }
  end

  test "derives the kind subsets from the registry" do
    assert_equal %w[ text integer decimal boolean date datetime enumeration ], names_where(&:scalar?)
    assert_equal %w[ text integer decimal boolean date enumeration ], names_where(&:accepts_default?)
    assert_equal %w[ text enumeration ], names_where(&:blank_string?)
    assert_equal NAMES - %w[ boolean ], names_where(&:presence_checked?)
    assert_equal Organizations::AttributeKind.names, Organizations::ModelAttribute::KINDS
    assert_equal names_where(&:accepts_default?), Organizations::ModelAttribute::DEFAULT_KINDS
  end

  private
  def names_where(&predicate)
    Organizations::AttributeKind.all.select(&predicate).map(&:name)
  end
end
