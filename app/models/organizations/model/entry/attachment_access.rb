# Quem pode baixar um anexo de registro: o blob assinado não é permissão, o registro dono tem de
# ser legível pelo usuário.
module Organizations::Model::Entry::AttachmentAccess
  extend ActiveSupport::Concern

  class_methods do
    # The signed blob id is not permission. Callers still need a readable attachment.
    def attachment_read_status(user, blob)
      tenant = current_tenant
      return :not_found if user.blank? || tenant.blank?
      return :not_found unless blob&.key.to_s.start_with?("#{tenant}/")

      statuses = ActiveStorage::Attachment.where(blob_id: blob.id).map do |attachment|
        attachment_record_status(user, attachment)
      end
      return :not_found if statuses.empty?
      return :ok if statuses.include?(:ok)
      return :forbidden if statuses.include?(:forbidden)

      :not_found
    end

    private
    def attachment_record_status(user, attachment)
      schema_model, record = entry_attachment(attachment)
      return :not_found unless schema_model && record

      project = Organizations::Project.where(id: schema_model.project_id).pick(:identifier)
      return :forbidden unless user.allow?(schema_model.identifier, :read, project:, scope: :own)
      return :ok if self.for(schema_model).visible_to(user, schema_model, action: :read).exists?(record.id)

      :not_found
    end

    def entry_attachment(attachment)
      type = attachment.record_type.to_s
      return unless type.start_with?("Organizations::Model::Entry::")

      Organizations::Model.live.find_each do |schema_model|
        next if schema_model.physical_table_name.blank?

        klass = self.for(schema_model)
        next unless klass.name == type

        return [ schema_model, klass.find_by(id: attachment.record_id) ]
      end
      nil
    end
  end
end
