# The team card of a home: the first faces, "N people in M groups" (each number opens its list) and,
# when someone never came in, a row that says who. `groups:` nil when the reader cannot see groups;
# `never:` { count:, names:, href: } or nil.
class Home::Team < Ui::Base
  def initialize(count:, people_href:, names: [], groups: nil, groups_href: nil, never: nil, **html)
    super(**html)
    @count = count
    @people_href = people_href
    @names = names
    @groups = groups
    @groups_href = groups_href
    @never = never if never && never[:count].to_i.positive?
  end

  private

  def people_label = t("home_blocks.team.people", count: @count)
  def groups_label = t("home_blocks.team.groups", count: @groups)

  def never_caption = @never[:names].to_sentence(locale: I18n.locale) + (@never[:count] > @never[:names].size ? t("home_blocks.team.more", count: @never[:count] - @never[:names].size) : "")
end
