# Direct upload is product-only (tenant host + Organizations::Session).
# Resource authorization belongs on attach (Organizations allow?), not here.
# Download rechecks record read; the signed id only expires.
# Blob keys and Disk paths are tenant-prefixed by activerecord-tenanted.
Rails.application.config.to_prepare do
  uploads = ActiveStorage::DirectUploadsController
  unless uploads.included_modules.include?(Organizations::DirectUploadAuthentication)
    uploads.include Organizations::DirectUploadAuthentication
  end

  [
    ActiveStorage::Blobs::RedirectController,
    ActiveStorage::Blobs::ProxyController,
    ActiveStorage::Representations::RedirectController,
    ActiveStorage::Representations::ProxyController,
    ActiveStorage::DiskController
  ].each do |controller|
    next if controller.ancestors.include?(Organizations::AttachmentDownloadAuthentication)

    controller.include Organizations::AttachmentDownloadAuthentication
  end

  [
    ActiveStorage::Blobs::ProxyController,
    ActiveStorage::Representations::ProxyController
  ].each do |controller|
    next if controller.ancestors.include?(Organizations::PrivateAttachmentProxy)

    controller.prepend Organizations::PrivateAttachmentProxy
  end
end
