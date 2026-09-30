class Tenancy::Record < ActiveRecord::Base
  self.abstract_class = true

  include Tenancy::Identifier

  tenanted "tenants"
end
