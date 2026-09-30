module Authorization::Authorizable
  extend ActiveSupport::Concern

  def allow?(resource, action, **context)
    authorization_checker.allow?(resource, action, **context)
  end

  private
  def authorization_checker
    authorization_checker_class.new(self)
  end

  def authorization_checker_class
    Authorization::Checker
  end
end
