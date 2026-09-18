class Tenancy::HostConstraint
  def initialize(kind)
    @kind = kind
  end

  def matches?(request)
    Tenancy::Host.kind(request.host) == @kind
  end
end
