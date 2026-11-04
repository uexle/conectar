# Configurações do plano de controle (ADR 0007). Sem secção ainda: as do admin chegam com o
# `/settings` do `admin.*`. Não lê nem herda nada de Organizations::Setting.
class Platform::Setting < ApplicationRecord
  include Settings::Store

  audited trail: Platform::AuditEvent, only: %w[ value ]
end
