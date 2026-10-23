class Authorization::Checker
  ACTIONS = {
    "read" => %w[ read ].freeze,
    "create" => %w[ create ].freeze,
    "update" => %w[ update ].freeze,
    "delete" => %w[ delete ].freeze,
    "manage" => %w[ read create update delete ].freeze
  }.freeze

  def initialize(user)
    @user = user
  end

  def allow?(resource, action, **context)
    needed = ACTIONS[action.to_s]
    return false unless needed

    granted = granted_actions(resource.to_s, **context)
    needed.all? { |name| granted.include?(name) }
  end

  private
  # One query on the first check, kept for this checker's life. The checker lives on the user
  # instance (Authorizable), which lives only in the request; `reload` drops it.
  def permissions
    @permissions ||= @user.permissions.to_a
  end

  def granted_actions(resource, **context)
    permissions.each_with_object([]) do |permission, granted|
      next unless applies?(permission, resource, **context)

      granted.concat(ACTIONS.fetch(permission.action, []))
    end
  end

  def applies?(permission, resource, **)
    permission.resource == resource
  end
end
