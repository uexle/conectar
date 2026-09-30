class Platform::StaffCredentials
  DEFAULT_EMAIL = "ops@example.com"

  def self.email
    ENV.fetch("CONNECTAR_STAFF_EMAIL", DEFAULT_EMAIL)
  end

  def self.password
    ENV["CONNECTAR_STAFF_PASSWORD"].presence
  end

  def self.sync!(email: self.email, password: self.password)
    new(email:, password:).sync!
  end

  def initialize(email:, password:)
    @email = email
    @password = password.presence
  end

  def sync!
    return if password.blank?

    user = Platform::User.find_by(email: email)
    return unless user
    return if user.authenticate(password)

    user.update!(password: password, password_confirmation: password)
  end

  private
  attr_reader :email, :password
end
