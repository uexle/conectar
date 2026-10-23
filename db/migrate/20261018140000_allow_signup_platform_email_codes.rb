class AllowSignupPlatformEmailCodes < ActiveRecord::Migration[8.1]
  # A sign_up code exists before the account does: it is keyed by email, with no user yet.
  def change
    change_column_null :platform_email_codes, :user_id, true
    add_index :platform_email_codes, %i[ email purpose ]
  end
end
