class Tenancy::HostConstraint
  def initialize(kind)
    @kind = kind
  end

  def matches?(request)
    return false unless Tenancy::Host.kind(request.host) == @kind
    return true unless @kind == :tenant

    slug = Tenancy::Host.tenant_slug(request.host)
    Platform::Organization.exists?(slug: slug, status: "success")
  end
end
