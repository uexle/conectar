class Tenancy::Record < ActiveRecord::Base
  self.abstract_class = true

  tenanted "tenants"
end
