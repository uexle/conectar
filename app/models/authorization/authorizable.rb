module Authorization::Authorizable
  extend ActiveSupport::Concern

  def allow?(resource, action, **context)
    authorization_checker.allow?(resource, action, **context)
  end

  # The checker keeps the permissions it loaded; a reloaded user checks against the database again.
  def reload(...)
    @authorization_checker = nil
    super
  end

  private
  def authorization_checker
    @authorization_checker ||= authorization_checker_class.new(self)
  end

  def authorization_checker_class
    Authorization::Checker
  end
end
