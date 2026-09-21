class TenantController < ApplicationController
  include Organizations::Authentication
  include Organizations::ProjectContext
  layout "tenant"
end
