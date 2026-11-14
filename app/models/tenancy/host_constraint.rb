class Tenancy::HostConstraint
  READY_TENANT = "conectar.ready_tenant"
  HANDOFF_CONSUME_PATH = "/handoff/consume"

  def self.handoff_consumption?(request)
    request.get? && request.path_info == HANDOFF_CONSUME_PATH && Tenancy::Host.tenant_slug(request.host).present?
  end

  def self.ready_tenant_slug(request)
    return request.get_header(READY_TENANT) if request.has_header?(READY_TENANT)

    slug = Tenancy::Host.tenant_slug(request.host)
    ready = slug if slug && Platform::Organization.exists?(slug:, status: "success")
    request.set_header(READY_TENANT, ready)
  end

  def initialize(kind)
    @kind = kind
  end

  def matches?(request)
    return self.class.ready_tenant_slug(request).present? if @kind == :tenant

    Tenancy::Host.kind(request.host) == @kind
  end
end
