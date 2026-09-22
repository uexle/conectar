class TenantController < ApplicationController
  include Organizations::Authentication
  layout "tenant"
end
