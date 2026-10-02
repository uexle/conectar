# Shared Solid Cache / MemoryStore across hosts. Every key gets the current
# tenant (or UNTENANTED) so rate limits and fetches never cross organizations.
class Tenancy::CacheNamespace
  UNTENANTED = "_"

  def self.call
    [ Rails.env, Tenancy::Record.current_tenant || UNTENANTED ].join(":")
  end
end
