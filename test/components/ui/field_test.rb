require "test_helper"

class Ui::FieldTest < ViewComponent::TestCase
  include ComponentTestHelper

  class User
    include ActiveModel::Model
    attr_accessor :email, :price, :due, :bio, :kind
  end

  def builder(object) = ActionView::Helpers::FormBuilder.new(:user, object, ActionView::Base.empty, {})

  test "the label points at the id of the control in every slot" do
    {
      with_input: {}, with_textarea: {}, with_select: { options: [ [ "A", "a" ] ] },
      with_number_input: {}, with_date_input: {}, with_file_drop: {}, with_combobox: { options: [ [ "A", "a" ] ] }
    }.each do |slot, args|
      render_inline(Ui::Field.new(name: "user[x]", label: "The label")) { |field| field.public_send(slot, **args) }

      assert_selector "label[for=user_x]", text: "The label"
      assert_selector "#user_x"
    end
  end

  test "a link can sit at the end of the label row" do
    render_inline(Ui::Field.new(name: "password", label: "Password")) do |field|
      field.with_label_link(href: "/password") { "Forgot password" }
      field.with_input(type: :password)
    end

    assert_selector "div.justify-between label[for=password] + span a[href='/password']", text: "Forgot password"
  end

  test "hint and error are rendered and linked from the control" do
    render_inline(Ui::Field.new(name: "email", label: "Email", hint: "Work address", error: "Is invalid")) { |field| field.with_input }

    assert_selector "p#email-hint", text: "Work address"
    assert_selector "p#email-error", text: "Is invalid"
    assert_selector "input#email + p#email-error + p#email-hint"
    assert_selector "input#email[aria-invalid=true][aria-describedby='email-hint email-error']"
  end

  test "without an error there is no aria-invalid" do
    render_inline(Ui::Field.new(name: "email", label: "Email", hint: "Work address")) { |field| field.with_input }

    assert_selector "input[aria-describedby=email-hint]"
    assert_no_selector "[aria-invalid]"
    assert_no_selector "p#email-error"
  end

  test "with a form the control takes name, id and value and the model error shows" do
    user = User.new(email: "ana@").tap { |u| u.errors.add(:email, "is invalid") }
    render_inline(Ui::Field.new(form: builder(user), attribute: :email, label: "Email")) { |field| field.with_input(type: :email) }

    assert_selector "input[name='user[email]'][id=user_email][value='ana@'][aria-invalid=true]"
    assert_selector "p#user_email-error", text: "is invalid"
    assert_no_selector ".field_with_errors"
  end

  test "an explicit error wins over the model error" do
    user = User.new.tap { |u| u.errors.add(:email, "from model") }
    render_inline(Ui::Field.new(form: builder(user), attribute: :email, label: "Email", error: "explicit")) { |field| field.with_input }

    assert_text "explicit"
    assert_no_text "from model"
  end

  test "the controls get the form values in the formatted slots" do
    user = User.new(price: BigDecimal("9.9"), due: Date.new(2026, 10, 18))
    render_inline(Ui::Field.new(form: builder(user), attribute: :price, label: "Price")) { |field| field.with_number_input(format: :currency) }

    assert_selector "input[type=hidden][name='user[price]'][value='9.90']", visible: :all
    assert_selector "label[for=user_price]"
  end

  test "an explicit id wins" do
    render_inline(Ui::Field.new(name: "email", id: "my-email", label: "Email")) { |field| field.with_input }

    assert_selector "label[for=my-email]"
    assert_selector "input#my-email"
  end

  test "needs a label, a slot and refuses class" do
    assert_raises(ArgumentError) { Ui::Field.new(name: "e", label: "") }
    assert_raises(ArgumentError) { render_inline(Ui::Field.new(name: "e", label: "E")) }
    assert_raises(ArgumentError) { Ui::Field.new(name: "e", label: "E", class: "x") }
  end

  test "submits the expected pairs inside a form" do
    user = User.new(email: "ana@example.com", price: BigDecimal("1240.5"), due: Date.new(2026, 10, 18), bio: "Hi", kind: "b")
    render_inline(Ui::Field.new(form: builder(user), attribute: :email, label: "E")) { |f| f.with_input }
    pairs = page.all("input, textarea, select", visible: :all).map { |el| [ el[:name], el[:value] ] }
    assert_equal [ [ "user[email]", "ana@example.com" ] ], pairs

    render_inline(Ui::Field.new(form: builder(user), attribute: :due, label: "D")) { |f| f.with_date_input }
    assert_equal [ [ "user[due]", "2026-10-18" ] ], page.all("input[name]", visible: :all).map { |el| [ el[:name], el[:value] ] }

    render_inline(Ui::Field.new(form: builder(user), attribute: :bio, label: "B")) { |f| f.with_textarea }
    assert_selector "textarea[name='user[bio]']", text: "Hi"

    render_inline(Ui::Field.new(form: builder(user), attribute: :kind, label: "K")) { |f| f.with_select(options: [ [ "A", "a" ], [ "B", "b" ] ]) }
    assert_selector "select[name='user[kind]'] option[value=b][selected]"
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::FieldPreview
  end
end
