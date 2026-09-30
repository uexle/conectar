# Direct upload is product-only (tenant host + Organizations::Session).
# Resource authorization belongs on attach (Organizations allow?), not here.
Rails.application.config.to_prepare do
  controller = ActiveStorage::DirectUploadsController
  next if controller.included_modules.include?(Organizations::DirectUploadAuthentication)

  controller.include Organizations::DirectUploadAuthentication
end
