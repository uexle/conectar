# Configurações do tenant (ADR 0007). Cada secção é um card de `/settings`.
class Organizations::Setting < Tenancy::Record
  include Settings::Store

  audited trail: Organizations::AuditEvent, only: %w[ value ]

  section :access do
    boolean :jwt_enabled, default: true
    boolean :basic_enabled, default: true

    validate_section { errors.add(:base, :all_disabled) unless jwt_enabled || basic_enabled }
  end

  # Como se entra no tenant e se há cadastro aberto (ADR 0007, 0011). Os métodos valem só para o login
  # web; a API segue a secção `access`. O Google só liga com as credenciais do ambiente. Nenhum membro
  # de `owners` fica sem um método ligado que consiga usar.
  section :authentication do
    boolean :password_enabled, default: true
    boolean :email_code_enabled, default: true
    boolean :google_enabled, default: false
    boolean :sign_up_enabled, default: false

    validate_section do
      if google_enabled && changing?(:google_enabled) && !Authentication::ExternalProvider.configured?
        errors.add(:google_enabled, :unavailable)
      end

      if !(password_enabled || email_code_enabled || google_enabled)
        errors.add(:base, :all_disabled)
      elsif Organizations::User.owners_locked_out?(password: password_enabled,
          email_code: email_code_enabled && ApplicationMailer.configured?,
          google: google_enabled && Authentication::ExternalProvider.configured?)
        errors.add(:base, :owner_locked_out)
      end
    end

    # Os caminhos do cadastro aberto; o limite do plano é de quem pergunta (`indisponível`, não 404).
    def email_sign_up? = sign_up_enabled && (password_enabled || email_code_enabled) && ApplicationMailer.configured?
    def google_sign_up? = sign_up_enabled && google_enabled && Authentication::ExternalProvider.configured?
  end
end
