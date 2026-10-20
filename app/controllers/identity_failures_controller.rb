# Where OmniAuth failures land (state mismatch, denied consent, provider error). The reason stays in
# the log; the browser gets one generic message.
class IdentityFailuresController < ApplicationController
  allow_unauthenticated_access

  def show
    toast_alert!(:identity_failed)
    redirect_to login_path
  end
end
