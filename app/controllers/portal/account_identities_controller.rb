# Disconnects a sign-in provider from the portal account. Connecting happens at the provider
# (OmniAuth) and ends in IdentitySessionsController.
class Portal::AccountIdentitiesController < PortalController
  include Authentication::IdentityDisconnection
end
