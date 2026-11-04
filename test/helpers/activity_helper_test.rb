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
  test "authentication phrases join the target naturally in both languages" do
    { "pt-BR" => { "request.denied" => "Ana teve o acesso negado em auditoria", "password.reset_requested" => "Ana solicitou a redefinição de senha para auditoria", "session.signed_in" => "Ana entrou como auditoria" },
      "en" => { "request.denied" => "Ana was denied access to auditoria", "password.reset_requested" => "Ana requested a password reset for auditoria", "session.signed_in" => "Ana signed in as auditoria" } }.each do |locale, sentences|
      I18n.with_locale(locale) do
        sentences.each do |action, expected|
          assert_equal expected, activity_sentence(Platform::AuditEvent.new(action:, actor_label: "Ana", auditable_label: "auditoria"))
        end
      end
    end
  end

  test "authentication without a recorded target still forms a sentence" do
    I18n.with_locale(:"pt-BR") do
      event = Platform::AuditEvent.new(action: "request.denied", actor_label: "Ana")
      assert_equal "Ana teve o acesso negado neste ambiente", activity_sentence(event)
      event.action = "session.sign_in_failed"
      assert_equal "Ana falhou ao entrar", activity_sentence(event)
    end
  end

  test "authentication does not repeat the same recorded actor and target" do
    event = Platform::AuditEvent.new(action: "session.signed_in", actor_label: "Ana Lima", auditable_label: "Ana Lima")
    assert_equal "Ana Lima signed in", activity_sentence(event)
  end
end
