# A presença de quem tem a grade de registros de um modelo aberta. Assinar exige `read` nele; cada
# entrada, sinal de vida perdido ou saída só avisa os outros, que recarregam a própria pilha.
class RecordsPresenceChannel < ApplicationCable::Channel
  def subscribed
    @model = Organizations::Model.live.includes(:project).find_by(id: params[:model])
    return reject unless current_user && @model &&
      current_user.allow?(@model.identifier, :read, project: @model.project.identifier, scope: :own)

    Organizations::Presence.where(model: @model, seen_at: ...Organizations::Presence::TTL.ago).delete_all
    @presence = Organizations::Presence.create!(organizations_user: current_user, model: @model, token: SecureRandom.uuid, seen_at: Time.current)
    @stream = Organizations::Model.stream_name(@model.id, :presence)
    stream_from @stream
    announce
  end

  # O sinal de vida da aba (a cada ~30 s): uma linha que expirou entre dois sinais volta.
  def appear
    return unless @presence

    if Organizations::Presence.where(id: @presence.id).update_all(seen_at: Time.current).zero?
      @presence = Organizations::Presence.create!(@presence.attributes.except("id").merge("seen_at" => Time.current))
      announce
    end
  end

  # Também quando o socket fecha, o que corre fora do tenant da conexão: daí o explícito.
  def unsubscribed
    return unless @presence

    Tenancy::Record.with_tenant(current_tenant) { Organizations::Presence.where(id: @presence.id).delete_all }
    announce
  end

  private
  def announce = ActionCable.server.broadcast(@stream, { changed: true })
end
