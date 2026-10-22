class Tenancy::Record < ActiveRecord::Base
  self.abstract_class = true

  include Tenancy::Identifier

  tenanted "tenants"

  # As classes de registro em cache são do banco que acabou: um tenant novo com o mesmo slug
  # começa do zero. `tenanted` prepende os métodos de classe do gem, então o gancho vai à frente deles.
  module EvictCatalogOnDestroy
    def destroy_tenant(tenant_name)
      super
      Organizations::Model::Entry::CatalogCache.evict_tenant(tenant_name)
    end
  end
  singleton_class.prepend EvictCatalogOnDestroy
end
