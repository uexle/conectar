# "Who has this role" in the role's sheet: one line with the totals, then one row per group with how
# many people it has and their avatars, and a last row for the groups the actor does not read.
# `audience` as RoleHolders takes it.
class RoleAudience < ViewComponent::Base
  PEOPLE = 4

  def initialize(audience:)
    @audience = audience
  end

  private

  def none? = @audience[:groups].empty? && @audience[:hidden].zero?

  def totals
    t("roles.sheet.holders", people: t("role_page.people", count: @audience[:people].size),
      groups: t("roles.sheet.groups", count: @audience[:groups].size + @audience[:hidden]))
  end

  def people_line(group) = group[:people].any? ? t("role_page.people", count: group[:people].size) : t("roles.sheet.no_people")
end
