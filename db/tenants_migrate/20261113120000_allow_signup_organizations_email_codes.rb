class AllowSignupOrganizationsEmailCodes < ActiveRecord::Migration[8.1]
  # The tenant's open sign up (Settings → Authentication): a sign_up code exists before the account
  # does, keyed by email, with no user yet. The same opening the portal had.
  def change
    change_column_null :organizations_email_codes, :user_id, true
    add_index :organizations_email_codes, %i[ email purpose ]
  end
end
