# Active Storage proxy responses are public and immutable. Stream without that
# cache so a shared cache cannot replay the bytes after authorization.
module Organizations::PrivateAttachmentProxy
  def show
    response.cache_control.replace(private: true, no_store: true)

    if is_a?(ActiveStorage::Blobs::ProxyController) && request.headers["Range"].present?
      send_blob_byte_range_data @blob, request.headers["Range"]
    elsif is_a?(ActiveStorage::Blobs::ProxyController)
      response.headers["Accept-Ranges"] = "bytes"
      response.headers["Content-Length"] = @blob.byte_size.to_s
      send_blob_stream @blob, disposition: params[:disposition]
    else
      send_blob_stream @representation, disposition: params[:disposition]
    end
  end
end
