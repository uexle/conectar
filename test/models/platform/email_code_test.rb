require "test_helper"

class Platform::EmailCodeTest < ActiveSupport::TestCase
  include MailTestHelper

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
    first = with_fixed_code(111_111) { Platform::EmailCode.issue(@user, purpose: :verify_email) }
    first_row = Platform::EmailCode.last
    second = with_fixed_code(222_222) { Platform::EmailCode.issue(@user, purpose: :verify_email) }

    assert_equal [ "111111", "222222" ], [ first, second ]
    assert_equal 1, Platform::EmailCode.where(user: @user).count
    assert_not Platform::EmailCode.exists?(first_row.id)
    assert_not Platform::EmailCode.verify(@user, purpose: :verify_email, code: first)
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

  test "a sign in code and a verification code are independent" do
    verify = Platform::EmailCode.issue(@user, purpose: :verify_email)
    sign_in = with_fixed_code(111_111) { Platform::EmailCode.issue(@user, purpose: :sign_in) }

    assert_equal 2, Platform::EmailCode.where(user: @user).count
    assert_not Platform::EmailCode.verify(@user, purpose: :sign_in, code: "000000")
    assert Platform::EmailCode.verify(@user, purpose: :verify_email, code: verify)
    assert Platform::EmailCode.verify(@user, purpose: :sign_in, code: sign_in)
  end

  test "the nonce is part of the digest: another browser never validates" do
    code = Platform::EmailCode.issue(@user, purpose: :sign_in, nonce: "browser-a")

    assert_not Platform::EmailCode.verify(@user, purpose: :sign_in, code:, nonce: "browser-b")
    assert_not Platform::EmailCode.verify(@user, purpose: :sign_in, code:)
    assert_equal 2, Platform::EmailCode.last.attempts
    assert Platform::EmailCode.verify(@user, purpose: :sign_in, code:, nonce: "browser-a")
  end

  test "only redeems when the row email still matches the user email" do
    code = Platform::EmailCode.issue(@user, purpose: :verify_email)
    Platform::EmailCode.last.update_columns(email: "other@example.com")

    assert_not Platform::EmailCode.verify(@user, purpose: :verify_email, code:)
    assert_equal 0, Platform::EmailCode.last.attempts
  end

  test "a sign up code has no user and is keyed by email" do
    code = Platform::EmailCode.issue(purpose: :sign_up, email: "new@example.com", payload: { "first_name" => "Ada" })
    record = Platform::EmailCode.last

    assert_nil record.user_id
    assert_equal "Ada", record.payload["first_name"]
    assert_not Platform::EmailCode.verify(purpose: :sign_up, email: "other@example.com", code:)
    assert_equal record, Platform::EmailCode.verify(purpose: :sign_up, email: "new@example.com", code:)
    assert_not Platform::EmailCode.verify(purpose: :sign_up, email: "new@example.com", code:)
  end

  test "a new sign up code for the same email replaces the previous one" do
    Platform::EmailCode.issue(purpose: :sign_up, email: "new@example.com")
    Platform::EmailCode.issue(purpose: :sign_up, email: "new@example.com")
    Platform::EmailCode.issue(purpose: :sign_up, email: "else@example.com")

    assert_equal 1, Platform::EmailCode.where(email: "new@example.com").count
    assert_equal 2, Platform::EmailCode.count
  end

  test "only a sign up code may exist without a user" do
    assert_raises(ActiveRecord::RecordInvalid) { Platform::EmailCode.issue(purpose: :verify_email, email: "new@example.com") }
  end

  test "old rows are pruned when a code is issued" do
    Platform::EmailCode.issue(@user, purpose: :verify_email)
    Platform::EmailCode.last.update_columns(expires_at: 2.days.ago)

    Platform::EmailCode.issue(platform_users(:two), purpose: :verify_email)

    assert_equal [ platform_users(:two).id ], Platform::EmailCode.pluck(:user_id)
  end

  test "N concurrent verifications of the same code yield one success" do
    code = Platform::EmailCode.issue(@user, purpose: :sign_in)

    results = concurrently(10) { Platform::EmailCode.verify(@user, purpose: :sign_in, code:) }

    assert_equal 1, results.count(&:itself)
  end

  test "concurrent wrong attempts are all counted and never pass the maximum" do
    code = Platform::EmailCode.issue(@user, purpose: :sign_in)
    wrong = code == "000000" ? "000001" : "000000"

    results = concurrently(12) { Platform::EmailCode.verify(@user, purpose: :sign_in, code: wrong) }

    assert results.none?
    assert_equal OneTimeCode::MAX_ATTEMPTS, Platform::EmailCode.last.attempts
    assert_not Platform::EmailCode.verify(@user, purpose: :sign_in, code:)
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

    assert @user.verify_email_with_code(code)
    assert_predicate @user.reload, :email_verified?

    verified_at = @user.email_verified_at
    assert @user.verify_email_with_code("anything")
    assert_equal verified_at, @user.reload.email_verified_at
  end

  private
  # Transactional tests share one connection between threads: each statement is atomic and the
  # threads interleave between them, which is what the single-use guards must survive.
  def concurrently(count)
    start = Queue.new
    threads = Array.new(count) do
      Thread.new do
        start.pop
        yield
      end
    end
    count.times { start << true }
    threads.map(&:value)
  end
end
