# Jobs: o `request_id` do pedido que enfileirou viaja no payload e as linhas do job
# levam `tenant` e `request_id` (o Active Job já etiqueta a classe e o id do job).
module LogContext::Job
  extend ActiveSupport::Concern

  included do
    around_perform :with_log_context
  end

  def serialize
    super.merge("request_id" => Current.request_id)
  end

  def deserialize(job_data)
    super
    @request_id = job_data["request_id"]
  end

  private
  def with_log_context(&block)
    Current.request_id = @request_id if @request_id
    tenant = Tenancy::Record.current_tenant
    tags = [ ("tenant=#{tenant}" if tenant), ("request_id=#{@request_id}" if @request_id) ].compact
    logger = ActiveJob::Base.logger
    logger.respond_to?(:tagged) ? logger.tagged(*tags, &block) : block.call
  end
end
