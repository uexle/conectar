# Sem coluna: o valor é um anexo do Active Storage com o nome do identificador.
class Organizations::AttributeKind::File < Organizations::AttributeKind
  def scalar? = false
  def file? = true

  # A URL assinada precisa do host do tenant do pedido: quem serializa passa `url_options`.
  def serialize(record, rule, url_options: {})
    attachment = record.public_send(rule[:identifier])
    { rule[:identifier] => (attachment_json(attachment, url_options) if attachment.attached?) }
  end

  def empty_value?(value) = !value.respond_to?(:attached?) || !value.attached?

  def format(value) = value.filename.to_s

  private
  def attachment_json(attachment, url_options)
    {
      "filename" => attachment.filename.to_s,
      "content_type" => attachment.content_type,
      "byte_size" => attachment.byte_size,
      "url" => Rails.application.routes.url_helpers.rails_blob_url(
        attachment, expires_in: Organizations::Model::Entry::FILE_URL_TTL, **url_options
      )
    }
  end
end
