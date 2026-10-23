class StaffEmailsController < StaffController
  include Formable::Screen

  require_permission "emails"

  def index
    @listing = Formable::Table.for(
      Platform::MailDelivery,
      params,
      id: "staff-emails",
      show_path: ->(delivery) { staff_email_path(delivery) }
    )
  end

  def show
    show_record Platform::MailDelivery.find(params[:id])
  end
end
