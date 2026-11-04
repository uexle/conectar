require "test_helper"

class ActivityHelperTest < ActionView::TestCase
  test "every catalog action has a sentence in both languages, including system and historical targets" do
    [ :en, :"pt-BR" ].each do |locale|
      I18n.with_locale(locale) do
        [ Platform::AuditEvent, Organizations::AuditEvent ].each do |klass|
          validator = klass.validators_on(:action).find { |validation| validation.is_a?(ActiveModel::Validations::InclusionValidator) }
          validator.options[:in].each do |action|
            text = activity_sentence(klass.new(action:, actor_label: "system", auditable_label: "Historical name"))
            assert_includes text, "Historical name", "#{locale}: #{action}"
            assert_includes text, I18n.t("activity.system")
            assert_not_includes text, "Translation missing"
          end
        end
      end
    end
  end
  test "authentication does not repeat the same recorded actor and target" do
    event = Platform::AuditEvent.new(action: "session.signed_in", actor_label: "Ana Lima", auditable_label: "Ana Lima")
    assert_equal "Ana Lima signed in", activity_sentence(event)
  end
end
