# Configurações do tenant (ADR 0007). Cada secção é um card de `/settings`.
class Organizations::Setting < Tenancy::Record
  include Settings::Store

  audited trail: Organizations::AuditEvent, only: %w[ value ]

  section :access do
    boolean :jwt_enabled, default: true
    boolean :basic_enabled, default: true

    validate_section { errors.add(:base, :all_disabled) unless jwt_enabled || basic_enabled }
  end

  # Entrar com Google no tenant (ADR 0011). Só liga com as credenciais do ambiente.
  section :authentication do
    boolean :google_enabled, default: false

    validate_section { errors.add(:google_enabled, :unavailable) if google_enabled && !Authentication::ExternalProvider.configured? }
  end
end
