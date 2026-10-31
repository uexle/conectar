# Agendado para o fim da espera de uma nova tentativa: a tela aberta passa a oferecê-la sozinha. Se
# a organização já voltou a ser pedida, ou a espera foi trocada por outra mais longa, não transmite.
class Platform::ReleaseRetryJob < ApplicationJob
  discard_on ActiveJob::DeserializationError

  def perform(organization)
    organization.broadcast_provisioning if organization.retry_allowed?
  end
end
