module Api::UserPayload
  private
  def require_data
    data = params.require(:data)
    raise ActionController::ParameterMissing, "data" unless data.is_a?(ActionController::Parameters)

    data
  end

  def serialized_user(user, account: false)
    data = {
      "id" => user.id,
      "first_name" => user.first_name,
      "last_name" => user.last_name,
      "email" => user.email,
      "group_identifiers" => user.groups.sort_by(&:identifier).map(&:identifier)
    }
    if account
      data["locale"] = user.locale
      data["appearance"] = user.appearance
    end
    data
  end

  def slice_blank_password(attrs)
    return attrs unless attrs[:password].blank?

    attrs.except(:password, :password_confirmation, :password_challenge)
  end
end
