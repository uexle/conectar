class RoleAudiencePreview < ViewComponent::Preview
  AUDIENCE = {
    groups: [
      { name: "Receptionist team", people: [ "Ana Lima", "Carla Dias", "Diego Alves", "Mariana Souza", "Rafael Costa" ] },
      { name: "Night shift", people: [] }
    ],
    hidden: 1,
    people: [ "Ana Lima", "Carla Dias", "Diego Alves", "Mariana Souza", "Rafael Costa" ]
  }.freeze

  def default
    render RoleAudience.new(audience: AUDIENCE)
  end

  def holders
    render RoleHolders.new(audience: AUDIENCE.merge(groups: AUDIENCE[:groups] * 2))
  end

  def nobody
    render RoleAudience.new(audience: { groups: [], hidden: 0, people: [] })
  end
end
