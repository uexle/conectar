# O que `Current` guarda de cada pedido (id, origem e IP): a auditoria e os logs leem daqui.
# A origem é `web` por omissão; a API sobrepõe `request_source`.
module RequestContext
  extend ActiveSupport::Concern

  included do
    before_action :set_request_context
  end

  private
  def set_request_context
    Current.request_id = request.request_id
    Current.source = request_source
    Current.ip_address = request.remote_ip
  end

  def request_source = "web"
end
