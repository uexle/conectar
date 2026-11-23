require "test_helper"

# Counts bcrypt hashing rounds so a test can prove two code paths pay the same cost.
module BcryptCallCounter
  class << self
    attr_accessor :calls
  end
  self.calls = 0

  def hash_secret(*)
    BcryptCallCounter.calls += 1
    super
  end
end
BCrypt::Engine.singleton_class.prepend(BcryptCallCounter)

class Platform::UserTest < ActiveSupport::TestCase
  test "downcases and strips email" do
    platform_user = Platform::User.new(email: " DOWNCASED@EXAMPLE.COM ")
    assert_equal "downcased@example.com", platform_user.email
  end

  test "email is writable on create and immutable afterwards" do
    user = Platform::User.create!(
      first_name: "Ada", last_name: "Lovelace", email: " ADA@Example.com ", password: "password"
    )
    assert_equal "ada@example.com", user.email
    user = user.class.find(user.id)

    assert user.update(first_name: "Augusta")
    assert user.update(email: " ADA@EXAMPLE.COM ")

    assert_not user.update(email: "other@example.com")
    assert_equal [ "cannot be changed" ], user.errors[:email]
    assert_equal "ada@example.com", user.reload.email
  end

  test "changing the email to a taken one reports only immutability" do
    user = platform_users(:one)

    assert_not user.update(email: platform_users(:two).email)
    assert_equal [ "cannot be changed" ], user.errors[:email]
  end

  test "email immutability message is translated" do
    user = platform_users(:one)
    user.email = "other@example.com"

    I18n.with_locale(:"pt-BR") do
      user.validate
      assert_equal [ "não pode ser alterado" ], user.errors[:email]
    end
  end

  test "email immutability also applies in the account context" do
    user = platform_users(:one)
    user.email = "other@example.com"

    assert_not user.save(context: :account)
    assert user.errors.of_kind?(:email, :immutable)
  end

  test "joins the default group on create" do
    platform_user = Platform::User.create!(
      first_name: "Ada",
      last_name: "Lovelace",
      email: "ada@example.com",
      password: "password"
    )

    assert_equal [ "users" ], platform_user.groups.map(&:identifier)
    assert_not platform_user.admin?
  end

  test "skip_default_group leaves the user without a membership" do
    platform_user = Platform::User.new(
      first_name: "Ops",
      last_name: "Staff",
      email: "ops@example.com",
      password: "password",
      skip_default_group: true
    )
    platform_user.save!

    assert_empty platform_user.groups
  end

  test "admin? is true when the user belongs to a restricted group" do
    assert platform_users(:staff).admin?
    assert_not platform_users(:one).admin?
  end

  test "name joins first and last name" do
    assert_equal "One User", platform_users(:one).name
  end

  test "grid density defaults to standard and refuses a value outside the list" do
    assert_equal "standard", platform_users(:one).grid_density
    platform_user = platform_users(:one)
    platform_user.grid_density = "huge"

    assert_not platform_user.valid?
    assert platform_user.errors.of_kind?(:grid_density, :inclusion)
  end

  test "keyboard shortcuts default to on and take only yes or no" do
    platform_user = platform_users(:one)
    assert platform_user.keyboard_shortcuts
    assert Platform::User.new.keyboard_shortcuts

    platform_user.keyboard_shortcuts = "maybe"
    assert_not platform_user.valid?
    assert platform_user.errors.of_kind?(:keyboard_shortcuts, :inclusion)

    platform_user.keyboard_shortcuts = "false"
    assert platform_user.valid?
    assert_equal false, platform_user.keyboard_shortcuts
  end

  test "defaults appearance to system" do
    assert_equal "system", platform_users(:one).appearance
    assert_equal "system", Platform::User.new.appearance
  end

  test "rejects an unknown appearance" do
    platform_user = platform_users(:one)
    platform_user.appearance = "neon"

    assert_not platform_user.valid?
    assert platform_user.errors.of_kind?(:appearance, :inclusion)
  end

  test "requires password confirmation when a new password is set" do
    platform_user = platform_users(:one)
    platform_user.password = "new-password"
    platform_user.password_confirmation = ""
    platform_user.password_challenge = "password"

    assert_not platform_user.valid?
    assert platform_user.errors.of_kind?(:password_confirmation, :blank)
  end

  test "requires the current password when a new password is set" do
    platform_user = platform_users(:one)
    platform_user.password = "new-password"
    platform_user.password_confirmation = "new-password"

    assert_not platform_user.valid?(:account)
    assert platform_user.errors.of_kind?(:password_challenge, :blank)
  end

  test "rejects the current password when it does not match" do
    platform_user = platform_users(:one)
    platform_user.password = "new-password"
    platform_user.password_confirmation = "new-password"
    platform_user.password_challenge = "nope"

    assert_not platform_user.valid?
    assert platform_user.errors.of_kind?(:password_challenge, :invalid)
  end

  test "does not require the current password outside the account context" do
    platform_user = platform_users(:one)
    platform_user.password = "new-password"
    platform_user.password_confirmation = "new-password"

    assert platform_user.valid?
  end

  test "does not require password confirmation on create" do
    platform_user = Platform::User.new(
      first_name: "Ada",
      last_name: "Lovelace",
      email: "ada@example.com",
      password: "password"
    )

    assert platform_user.valid?
  end

  test "refuses to remove the actor themselves" do
    staff = platform_users(:staff)

    assert_not staff.removable?(actor: staff)
    assert_not staff.remove(actor: staff)
    assert staff.errors.of_kind?(:base, :self)
    assert Platform::User.exists?(staff.id)
  end

  test "refuses to remove a user who still has an organization" do
    creator = platform_users(:one)
    Platform::Organization.register(platform_user: creator, name: "Acme", slug: "acme")

    assert_not creator.removable?(actor: platform_users(:staff))
    assert_not creator.remove(actor: platform_users(:staff))
    assert creator.errors.of_kind?(:base, :restricted)
  end

  test "is valid without a password and starts unverified" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")

    assert_nil user.password_digest
    assert_not user.password_set?
    assert_not user.email_verified?
    assert platform_users(:one).password_set?
    assert_not platform_users(:one).email_verified?
  end

  test "signs up with the code: verified, default group, with or without a password" do
    digest = BCrypt::Password.create("secret123", cost: 4)
    code = Platform::EmailCode.issue(purpose: :sign_up, email: "ada@example.com", nonce: "n",
      payload: { "first_name" => "Ada", "last_name" => "Lovelace", "password_digest" => digest })

    user = Platform::User.sign_up_with_email_code(email: "ada@example.com", code:, nonce: "n")

    assert_predicate user, :persisted?
    assert_predicate user, :email_verified?
    assert user.authenticate("secret123")
    assert user.groups.exists?(identifier: "users")

    code = Platform::EmailCode.issue(purpose: :sign_up, email: "bob@example.com", nonce: "n",
      payload: { "first_name" => "Bob", "last_name" => "Nopass" })
    user = Platform::User.sign_up_with_email_code(email: "bob@example.com", code:, nonce: "n")

    assert_predicate user, :persisted?
    assert_not user.password_set?
    assert_predicate user, :email_verified?
  end

  test "signing up with a wrong code or another browser nonce creates nothing" do
    code = Platform::EmailCode.issue(purpose: :sign_up, email: "ada@example.com", nonce: "n",
      payload: { "first_name" => "Ada", "last_name" => "Lovelace" })

    assert_no_difference -> { Platform::User.count } do
      assert_nil Platform::User.sign_up_with_email_code(email: "ada@example.com", code: "000000", nonce: "n")
      assert_nil Platform::User.sign_up_with_email_code(email: "ada@example.com", code:, nonce: "other")
    end
  end

  test "accepts a single address only: no list of recipients" do
    %w[ a@example.com first.last+tag@example.co ].each do |email|
      assert Platform::User.new(first_name: "A", last_name: "B", email:).valid?, email
    end

    [ "a@example.com, b@example.com", "a@example.com;b@example.com", "a@example.com b@example.com",
      "a@example.com\r\nBcc: b@example.com", "<a@example.com>", "a@example.com,b@example.com,c@example.com" ].each do |email|
      user = Platform::User.new(first_name: "A", last_name: "B", email:)

      assert_not user.valid?, email.inspect
      assert user.errors.of_kind?(:email, :invalid)
    end
  end

  test "two concurrent confirmations of the same sign up code create one account" do
    code = Platform::EmailCode.issue(purpose: :sign_up, email: "ada@example.com", nonce: "n",
      payload: { "first_name" => "Ada", "last_name" => "Lovelace" })

    users = concurrently(2) { Platform::User.sign_up_with_email_code(email: "ada@example.com", code:, nonce: "n") }

    assert_equal 1, users.compact.count(&:persisted?)
    assert_equal 1, Platform::User.where(email: "ada@example.com").count
  end

  test "a unique index violation while signing up is an email already taken" do
    code = Platform::EmailCode.issue(purpose: :sign_up, email: "ada@example.com", nonce: "n",
      payload: { "first_name" => "Ada", "last_name" => "Lovelace" })
    original = Platform::User.method(:create)
    Platform::User.define_singleton_method(:create) { |*, **| raise ActiveRecord::RecordNotUnique }

    user = Platform::User.sign_up_with_email_code(email: "ada@example.com", code:, nonce: "n")

    assert_not user.persisted?
    assert user.errors.of_kind?(:email, :taken)
  ensure
    Platform::User.define_singleton_method(:create, original)
  end

  test "signing up with an email that now has an account does not persist" do
    code = Platform::EmailCode.issue(purpose: :sign_up, email: platform_users(:one).email, nonce: "n",
      payload: { "first_name" => "Ada", "last_name" => "Lovelace" })

    user = Platform::User.sign_up_with_email_code(email: platform_users(:one).email, code:, nonce: "n")

    assert_not user.persisted?
  end

  test "refuses to clear the password of an account that has one" do
    user = platform_users(:one)
    digest = user.password_digest

    assert_not user.update(password: nil)
    assert user.errors.of_kind?(:password, :blank)
    assert_equal digest, user.reload.password_digest
  end

  test "keeps an account without a password valid when other attributes change" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass2@example.com")

    assert user.update(first_name: "Grace")
    assert user.update(password: nil)
    assert_nil user.reload.password_digest
  end

  test "rejects a password longer than 72 bytes and a mismatched confirmation on create" do
    user = Platform::User.new(first_name: "Ada", last_name: "Lovelace", email: "long@example.com", password: "a" * 73)
    assert_not user.valid?
    assert user.errors.of_kind?(:password, :password_too_long)

    user = Platform::User.new(first_name: "Ada", last_name: "Lovelace", email: "conf@example.com",
                              password: "password", password_confirmation: "other")
    assert_not user.valid?
    assert user.errors.of_kind?(:password_confirmation, :confirmation)
  end

  test "verify_email! stamps once and is idempotent" do
    user = platform_users(:one)
    first = Time.zone.parse("2026-10-18 10:00:00")

    assert_same user, user.verify_email!(at: first)
    assert user.reload.email_verified?
    assert_equal first, user.email_verified_at

    user.verify_email!(at: first + 1.day)
    assert_equal first, user.reload.email_verified_at
  end

  test "authenticate_by returns nil for a passwordless account and still pays the bcrypt cost" do
    Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    Platform::User.authenticate_by(email: "nopass@example.com", password: "warm-up")

    wrong_password = bcrypt_calls { assert_nil Platform::User.authenticate_by(email: "one@example.com", password: "nope") }
    passwordless = bcrypt_calls { assert_nil Platform::User.authenticate_by(email: "nopass@example.com", password: "nope") }
    unknown = bcrypt_calls { assert_nil Platform::User.authenticate_by(email: "nobody@example.com", password: "nope") }

    assert_operator wrong_password, :>, 0
    assert_equal wrong_password, passwordless
    assert_equal wrong_password, unknown
    assert_equal platform_users(:one), Platform::User.authenticate_by(email: "one@example.com", password: "password")
  end

  test "account context asks no current password for the first one" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    user.password = "new-password"
    user.password_confirmation = "new-password"

    assert user.valid?(:account)
  end

  test "account context still asks the current password to change an existing one" do
    user = platform_users(:one)
    user.password = "new-password"
    user.password_confirmation = "new-password"

    assert_not user.valid?(:account)
    assert user.errors.of_kind?(:password_challenge, :blank)
  end

  test "setting a password on a passwordless account revokes its sessions" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    user.sessions.create!

    assert_difference -> { user.sessions.count }, -1 do
      user.update!(password: "new-password", password_confirmation: "new-password")
    end
    assert user.password_set?
  end

  test "keeps the loaded permissions on the instance until reload" do
    staff = platform_users(:staff)
    assert staff.allow?(:organizations, :manage)

    Platform::User.uncached do
      assert_no_queries do
        assert staff.allow?(:platform_users, :read)
        assert staff.allow?(:billing, :update, project: "acme")
      end
    end

    staff.memberships.destroy_all
    assert staff.allow?(:organizations, :manage), "the same instance keeps what it loaded"
    assert_not staff.reload.allow?(:organizations, :manage)
  end

  private
  def bcrypt_calls
    before = BcryptCallCounter.calls
    yield
    BcryptCallCounter.calls - before
  end
end
