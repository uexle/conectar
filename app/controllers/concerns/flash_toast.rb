module FlashToast
  extend ActiveSupport::Concern

  # flash key == toast kind: notice (success), alert (error), warning
  TOAST_KINDS = %i[ notice alert warning ].freeze

  private
  def toast_created!(now: false) = toast_notice!(:created, now:)
  def toast_updated!(now: false) = toast_notice!(:updated, now:)
  def toast_deleted!(now: false) = toast_notice!(:deleted, now:)
  def toast_published!(now: false) = toast_notice!(:published, now:)
  def toast_organization_requested!(now: false) = toast_notice!(:organization_requested, now:)
  def toast_organization_canceled!(now: false) = toast_notice!(:organization_canceled, now:)
  def toast_account_updated!(now: false) = toast_notice!(:account_updated, now:)
  def toast_settings_updated!(now: false) = toast_notice!(:settings_updated, now:)
  def toast_password_reset_sent!(now: false) = toast_notice!(:password_reset_sent, now:)
  def toast_password_reset!(now: false) = toast_notice!(:password_reset, now:)

  # A notice with an Undo button (`Ui::Toast`): a POST to `href` reverses what was done.
  def toast_undo!(message_or_key, href)
    flash[:undo] = { "message" => resolve_toast_message(message_or_key), "href" => href }
  end

  def toast_notice!(message_or_key, now: false) = assign_flash_toast(:notice, message_or_key, now:)
  def toast_alert!(message_or_key, now: false) = assign_flash_toast(:alert, message_or_key, now:)
  def toast_warning!(message_or_key, now: false) = assign_flash_toast(:warning, message_or_key, now:)

  def assign_flash_toast(kind, message_or_key, now: false)
    raise ArgumentError, "unknown toast kind: #{kind.inspect}" unless TOAST_KINDS.include?(kind)

    message = resolve_toast_message(message_or_key)
    if now
      flash.now[kind] = message
    else
      flash[kind] = message
    end
  end

  def resolve_toast_message(message_or_key)
    case message_or_key
    when Symbol then t("flash.#{message_or_key}")
    else message_or_key
    end
  end
end
