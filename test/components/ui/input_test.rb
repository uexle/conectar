require "test_helper"

class Ui::InputTest < ViewComponent::TestCase
  include ComponentTestHelper

  class Person
    include ActiveModel::Model
    attr_accessor :email, :secret, :scheduled_at
  end

  def builder(object) = ActionView::Helpers::FormBuilder.new(:user, object, ActionView::Base.empty, {})

  test "without a form it renders a named input and derives the id from the name" do
    render_inline(Ui::Input.new(name: "user[email]", type: :email, value: "ana@example.com", required: true, autocomplete: "email"))

    assert_selector "input[type=email][name='user[email]'][id=user_email][value='ana@example.com'][required][autocomplete=email]"
  end

  test "with a form the name, id and value come from the builder and the object" do
    render_inline(Ui::Input.new(form: builder(Person.new(email: "ana@example.com")), attribute: :email))

    assert_selector "input[name='user[email]'][id=user_email][value='ana@example.com']"
    assert_no_selector ".field_with_errors"
  end

  test "a formatted datetime takes precedence over the form object's value" do
    person = Person.new(scheduled_at: Time.utc(2026, 11, 10, 14, 30))
    render_inline(Ui::Input.new(form: builder(person), attribute: :scheduled_at, type: :"datetime-local", value: "2026-11-10T14:30"))

    assert_selector "input[type=datetime-local][id=user_scheduled_at][value='2026-11-10T14:30']"
  end

  test "an object with errors does not wrap the input" do
    person = Person.new(email: "x").tap { |p| p.errors.add(:email, "is invalid") }
    render_inline(Ui::Input.new(form: builder(person), attribute: :email))

    assert_no_selector ".field_with_errors"
    assert_selector "input[name='user[email]']"
  end

  test "needs a name without a form" do
    assert_raises(ArgumentError) { Ui::Input.new }
  end

  test "refuses a type outside the list, including number and date" do
    %i[number date checkbox].each { |type| assert_raises(ArgumentError) { Ui::Input.new(name: "n", type:) } }
  end

  test "a password never writes its value" do
    render_inline(Ui::Input.new(form: builder(Person.new(secret: "hunter2")), attribute: :secret, type: :password))
    assert_selector "input[type=password]"
    assert_no_selector "input[value]"

    render_inline(Ui::Input.new(name: "pw", type: :password, value: "hunter2"))
    assert_no_selector "input[value]"
  end

  test "disabled and aria-invalid reach the input" do
    render_inline(Ui::Input.new(name: "n", disabled: true, aria: { invalid: true }))

    assert_selector "input[disabled][aria-invalid=true]"
  end

  test "refuses class and style" do
    assert_raises(ArgumentError) { Ui::Input.new(name: "n", class: "x") }
    assert_raises(ArgumentError) { Ui::Input.new(name: "n", style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::InputPreview
  end
end
