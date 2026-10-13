module ApiTestHelper
  def tenant_api_host(slug = "acme")
    "#{slug}.conectar.localhost"
  end

  def json_error
    response.parsed_body.fetch("error")
  end

  def json_data
    response.parsed_body.fetch("data")
  end

  def bearer_header(token)
    { "Authorization" => "Bearer #{token}" }
  end

  def basic_header(email, password)
    { "Authorization" => "Basic #{Base64.strict_encode64("#{email}:#{password}")}" }
  end

  def issue_token(email, slug: "acme")
    Tenancy::Record.with_tenant(slug) do
      Access::Token.issue(Organizations::User.find_by!(email: email))
    end
  end

  def grant_api!(user, actions)
    suffix = SecureRandom.hex(4)
    role = Organizations::Role.create!(name: "Api #{actions.join}-#{suffix}")
    actions.each do |action|
      role.permissions.create!(project: "*", resource: "api", action: action, scope: "all")
    end
    group = Organizations::Group.create!(name: "Api #{actions.join}-#{suffix}")
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
  end

  def with_rate_limit_cache
    previous = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new(namespace: -> { Tenancy::CacheNamespace.call })
    yield
  ensure
    Rails.cache = previous
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include ApiTestHelper
end
