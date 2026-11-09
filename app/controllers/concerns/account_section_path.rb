# The account page opened on one of its sections (`:security`, `:sessions`…): below `sm` its tab
# (`?section=`, SettingsLayout), from `sm` scrolled to it (the anchor). The one place that spells the
# `account-` ids outside the account's own partials. Included where `account_settings_path` exists:
# the Portal, Tenant and Staff bases and the OmniAuth callback.
module AccountSectionPath
  extend ActiveSupport::Concern

  included do
    helper_method :account_section_path
  end

  private

  def account_section_path(section)
    id = "account-#{section}"
    "#{account_settings_path}?#{{ section: id }.to_query}##{id}"
  end
end
