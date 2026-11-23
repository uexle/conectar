# The theme and language buttons of the public frame (PATCH /preferences, apex only). A signed-in
# Platform::User keeps the choice on the account; a visitor, in a host-only cookie of the apex,
# with no session. Back to the page of the same host it came from; a value off the list is 422.
class PreferencesController < ApplicationController
  allow_unauthenticated_access

  def update
    choice = params.permit(*Localizable::VISITOR_PREFERENCES.keys).to_h.symbolize_keys
    return head :unprocessable_content unless valid?(choice)

    if (user = resume_session&.platform_user)
      # Only the preference, already checked against its list: another attribute of the account that
      # no longer validates (a legacy user) must not make the button fail.
      user.update_columns(**choice, updated_at: Time.current)
    else
      choice.each { |name, value| cookies[name] = { value:, expires: 1.year, httponly: true, same_site: :lax, secure: Rails.env.production? } }
    end

    redirect_back_or_to root_path, allow_other_host: false, status: :see_other
  end

  private
  def valid?(choice)
    choice.any? && choice.all? { |name, value| Localizable::VISITOR_PREFERENCES.fetch(name).include?(value) }
  end
end
