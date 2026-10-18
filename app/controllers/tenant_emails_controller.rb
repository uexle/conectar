class TenantEmailsController < TenantController
  include Formable::Screen

  require_permission "emails"

  def index
    @listing = Formable::Table.for(
      Organizations::MailDelivery,
      params,
      id: "tenant-emails",
      show_path: ->(delivery) { tenant_email_path(delivery) }
    )
  end

  def show
    show_record Organizations::MailDelivery.find(params[:id])
  end
end
