# Who has a role, under its name (P7): how many people, up to three of its groups and "+N groups" for
# the rest (the ones the actor does not read included). `audience`: { groups: [ { name:, people: } ],
# hidden:, people: } as Authorization::RoleAdministration gives it.
class RoleHolders < ViewComponent::Base
  SHOWN = 3

  def initialize(audience:)
    @audience = audience
  end

  private

  def nobody? = @audience[:groups].empty? && @audience[:hidden].zero?

  def shown = @audience[:groups].first(SHOWN)

  def more = @audience[:groups].size - shown.size + @audience[:hidden]
end
