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
  test "a record event names its actor from the page's people: current name, removed person or system" do
    event = ->(**actor) { Organizations::AuditEvent.new(action: "record.updated", category: "record", actor_label: nil, auditable_label: "notes 7", **actor) }

    assert_equal "Ana changed notes 7", activity_sentence(event.call(actor_type: Organizations::User.name, actor_id: 5))
    assert_equal "Removed person", activity_actor(event.call(actor_type: Organizations::User.name, actor_id: 6))
    assert_equal "System", activity_actor(event.call(actor_type: nil, actor_id: nil))
    assert_equal "System", activity_actor(Organizations::AuditEvent.new(action: "user.created", category: "user", actor_label: ""))
  end

  test "a record event names its target by today's model name and id, or the recorded label when the model is gone" do
    event = Organizations::AuditEvent.new(action: "record.updated", category: "record", actor_type: Organizations::User.name, actor_id: 5,
                                          auditable_label: "notes 7", auditable_id: 7, model_id: 3)

    assert_equal "Ana changed Note #7", activity_sentence(event)
    assert_equal "Note #7 edited", activity_title(event)
    event.model_id = 4
    assert_equal "Ana changed notes 7", activity_sentence(event)
  end

  test "an admin event as a summary row: the actor without its parenthesis, the sentence after it, the status only when it failed" do
    event = Platform::AuditEvent.new(id: 9, action: "organization.status_changed", actor_label: "Ana Silva (ana@example.com)", auditable_label: "Acme", outcome: "success")

    row = activity_history_entry(event, href: "/audit/9")
    assert_equal({ actor: "Ana Silva", person: true, sentence: "changed the state of Acme", href: "/audit/9", status: nil }, row)

    event.assign_attributes(actor_label: "system", outcome: "failure")
    row = activity_history_entry(event, href: "/audit/9")
    assert_equal [ "System", false, "changed the state of Acme" ], row.values_at(:actor, :person, :sentence)
    assert_includes row[:status], "Failure"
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

  private
  def activity_people = { 5 => "Ana" }
  def activity_models = { 3 => { name: "Note", project_id: 1, project: "CRM" } }
end
