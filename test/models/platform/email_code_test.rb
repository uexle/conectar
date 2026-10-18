require "test_helper"

class Platform::EmailCodeTest < ActiveSupport::TestCase
  setup { @user = platform_users(:one) }

  test "issues a six digit code stored only as a digest" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email, ip_address: "10.0.0.1")
    record = Platform::EmailCode.last

    assert_match(/\A\d{6}\z/, code)
    assert_not_equal code, record.code_digest
    assert_no_match(/#{code}/, record.attributes.except("code_digest").values.join(" "))
    assert_equal @user.email, record.email
    assert_equal "10.0.0.1", record.ip_address
    assert_equal 0, record.attempts
    assert_in_delta 10.minutes.from_now, record.expires_at, 5
  end

  test "verifies the code once" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email)

    assert Platform::EmailCode.verify(@user, purpose: :verify_email, code:)
    assert_not Platform::EmailCode.verify(@user, purpose: :verify_email, code:)
    assert_not_nil Platform::EmailCode.last.consumed_at
  end

  test "ignores whitespace around the digits" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email)

    assert Platform::EmailCode.verify(@user, purpose: :verify_email, code: " #{code[0, 3]} #{code[3, 3]} ")
  end

  test "a new code invalidates the previous ones" do
    first = Platform::EmailCode.issue(@user, purpose: :verify_email)
    second = Platform::EmailCode.issue(@user, purpose: :verify_email)

    assert_equal 1, Platform::EmailCode.where(user: @user).count
    assert_not Platform::EmailCode.verify(@user, purpose: :verify_email, code: first) unless first == second
    assert Platform::EmailCode.verify(@user, purpose: :verify_email, code: second)
  end

  test "a wrong code counts an attempt and the fifth wrong one burns the code" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email)
    wrong = code == "000000" ? "000001" : "000000"

    4.times { assert_not Platform::EmailCode.verify(@user, purpose: :verify_email, code: wrong) }
    assert_equal 4, Platform::EmailCode.last.attempts
    assert_not Platform::EmailCode.verify(@user, purpose: :verify_email, code: wrong)
    assert_equal 5, Platform::EmailCode.last.attempts

    assert_not Platform::EmailCode.verify(@user, purpose: :verify_email, code:)
    assert_equal 5, Platform::EmailCode.last.attempts
  end

  test "the fifth attempt still accepts the right code" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email)
    wrong = code == "000000" ? "000001" : "000000"

    4.times { Platform::EmailCode.verify(@user, purpose: :verify_email, code: wrong) }

    assert Platform::EmailCode.verify(@user, purpose: :verify_email, code:)
  end

  test "an expired code is dead" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email)

    travel 10.minutes + 1.second do
      assert_not Platform::EmailCode.verify(@user, purpose: :verify_email, code:)
    end
  end

  test "a code of another user never validates" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email)

    assert_not Platform::EmailCode.verify(platform_users(:two), purpose: :verify_email, code:)
    assert Platform::EmailCode.verify(@user, purpose: :verify_email, code:)
  end

  test "the digest binds the code to user, purpose and email" do
    code = "123456"
    digest = Platform::EmailCode.digest(@user.id, "verify_email", @user.email, code)

    assert_not_equal digest, Platform::EmailCode.digest(platform_users(:two).id, "verify_email", @user.email, code)
    assert_not_equal digest, Platform::EmailCode.digest(@user.id, "other", @user.email, code)
    assert_not_equal digest, Platform::EmailCode.digest(@user.id, "verify_email", "other@example.com", code)
    assert_not_equal digest, Platform::EmailCode.digest(@user.id, "verify_email", @user.email, "654321")
  end

  test "compares the digest in constant time" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email)
    compared = []
    original = ActiveSupport::SecurityUtils.method(:secure_compare)
    ActiveSupport::SecurityUtils.define_singleton_method(:secure_compare) { |a, b| compared << [ a, b ]; original.call(a, b) }

    Platform::EmailCode.verify(@user, purpose: :verify_email, code:)

    assert_equal [ Platform::EmailCode.last.code_digest ], compared.map(&:last)
  ensure
    ActiveSupport::SecurityUtils.define_singleton_method(:secure_compare, original)
  end

  test "rejects an unknown purpose" do
    assert_raises(ActiveRecord::RecordInvalid) { Platform::EmailCode.issue(@user, purpose: :login) }
  end

  test "destroying the user deletes the codes" do
    Platform::EmailCode.issue(platform_users(:two), purpose: :verify_email)

    assert_difference -> { Platform::EmailCode.count }, -1 do
      platform_users(:two).destroy
    end
  end

  test "the user verifies the email with the code and is idempotent afterwards" do
    code = @user.issue_email_code(purpose: :verify_email)

    assert_not @user.verify_email_with_code("000000") unless code == "000000"
    assert @user.verify_email_with_code(code)
    assert_predicate @user.reload, :email_verified?

    verified_at = @user.email_verified_at
    assert @user.verify_email_with_code("anything")
    assert_equal verified_at, @user.reload.email_verified_at
  end
end
