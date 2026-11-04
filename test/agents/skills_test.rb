require "test_helper"
require "yaml"

# As skills seguem o padrão Agent Skills (agentskills.io); o Claude Code as lê por symlink em .claude/skills.
class SkillsTest < ActiveSupport::TestCase
  STANDARD_FIELDS = %w[name description license compatibility metadata allowed-tools].freeze
  SKILLS = Rails.root.join(".agents/skills")

  test "every skill follows the open standard" do
    assert_not_empty skills
    skills.each do |dir|
      front = YAML.safe_load(dir.join("SKILL.md").read[/\A---\n(.*?)\n---\n/m, 1])

      assert_equal dir.basename.to_s, front["name"]
      assert_match(/\A[a-z0-9]+(-[a-z0-9]+)*\z/, front["name"])
      assert_includes 1..1024, front["description"].size, dir
      assert_empty front.keys - STANDARD_FIELDS, dir
    end
  end

  test "the body of a skill stays free of tool-specific syntax" do
    skills.each { |dir| assert_not_includes dir.join("SKILL.md").read, "$ARGUMENTS", dir }
  end

  test "claude code reaches every skill through a symlink" do
    skills.each do |dir|
      link = Rails.root.join(".claude/skills", dir.basename)

      assert link.symlink?, link
      assert_equal dir.realpath, link.realpath
    end
  end

  private

  def skills = SKILLS.children.select(&:directory?)
end
