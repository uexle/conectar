module Formable::Screen
  private
  def show_record(record, edit_path: nil, destroy_path: nil, update_path: nil)
    @record = record
    @formable = Formable::Form.new(
      record,
      mode: :show,
      surface: :page,
      edit_path:,
      destroy_path:,
      update_path:
    )
    render "formable/show" unless lookup_context.template_exists?("show", [ controller_path ])
  end

  def edit_record(record, show_path:, update_path:, destroy_path: nil, status: nil)
    @record = record
    @formable = Formable::Form.new(
      record,
      mode: :edit,
      surface: formable_surface,
      show_path:,
      update_path:,
      destroy_path:
    )
    options = status ? { status: } : {}
    return render(partial: "formable/modal", layout: false, locals: { formable: @formable }, **options) if formable_modal?

    if lookup_context.template_exists?("edit", [ controller_path ])
      render :edit, **options
    else
      render "formable/edit", **options
    end
  end

  def formable_modal?
    turbo_frame_request? || params[:formable_surface].to_s == "modal"
  end

  def formable_modal_submission?
    params[:formable_surface].to_s == "modal"
  end

  def formable_surface
    formable_modal? ? :modal : :page
  end
end
