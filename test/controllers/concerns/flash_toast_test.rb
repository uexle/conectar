require "test_helper"

class FlashToastTest < ActiveSupport::TestCase
  class Host
    include FlashToast

    attr_reader :flash

    def initialize
      @flash = ActionDispatch::Flash::FlashHash.new
    end

    def t(key, **) = I18n.t(key, **)
  end

  setup { @host = Host.new }

  test "toast_notice assigns flash notice from a locale key" do
    @host.send(:toast_notice!, :created)

    assert_equal I18n.t("flash.created"), @host.flash[:notice]
  end

  test "toast_alert accepts ActiveModel error messages" do
    @host.send(:toast_alert!, [ "Name is invalid", "Email is taken" ])

    assert_equal [ "Name is invalid", "Email is taken" ], @host.flash[:alert]
  end

  test "toast_warning prepares the warning flash kind" do
    @host.send(:toast_warning!, "Heads up")

    assert_equal "Heads up", @host.flash[:warning]
  end

  test "toast_alert now keeps the message for the current request" do
    @host.send(:toast_alert!, :rate_limited, now: true)

    assert_equal I18n.t("flash.rate_limited"), @host.flash[:alert]
  end

  test "rejects an unknown toast kind" do
    assert_raises ArgumentError do
      @host.send(:assign_flash_toast, :info, "nope")
    end
  end
end
