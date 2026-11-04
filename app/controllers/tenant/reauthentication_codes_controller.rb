class Tenant::ReauthenticationCodesController < TenantController
  include Authentication::ReauthenticationCodeRequest
end
