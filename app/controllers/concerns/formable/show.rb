module Formable::Show
  private
  def show_record(record)
    @record = record
    render "shows/show" unless lookup_context.template_exists?("show", [ controller_path ])
  end
end
