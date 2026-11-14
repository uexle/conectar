class Tenancy::Host
  RESERVED = %w[
    www admin app api mail status support help docs static assets cdn pages raspberry dashboard
  ].freeze

  # Same shape as Platform::Organization::SLUG_FORMAT, without anchors.
  # production.rb HostAuthorization uses the same character class inline.
  LABEL = /[a-z0-9]{3,32}/

  class << self
    def apex
      Rails.env.local? ? "conectar.localhost" : ENV.fetch("APP_HOST")
    end

    def kind(host)
      classify(host).first
    end

    def slug(host)
      classify(host).last
    end

    def tenant_slug(host)
      type, label = classify(host)
      type == :tenant ? label : nil
    end

    def tenant_hostname(slug)
      return unless slug.is_a?(String)

      host = "#{slug}.#{apex}"
      host if tenant_slug(host) == slug
    end

    def tenant_address?(host)
      label = subdomain(hostname(host))
      label.present? && label != "admin" && !RESERVED.include?(label)
    end

    def www?(host)
      hostname(host) == "www.#{apex}"
    end

    def handoff_url_options(request)
      Rails.env.local? ? { protocol: request.scheme, port: request.port } : { protocol: "https", port: 443 }
    end

    def origin(slug:, scheme: "https", port: nil)
      host = "#{slug}.#{apex}"
      default_port = scheme == "https" ? 443 : 80
      if port.nil? || port.to_i == default_port
        "#{scheme}://#{host}"
      else
        "#{scheme}://#{host}:#{port}"
      end
    end

    private
      def hostname(host)
        host.to_s.downcase.split(":").first
      end

      def subdomain(name)
        suffix = ".#{apex}"
        return unless name&.end_with?(suffix)

        label = name.delete_suffix(suffix)
        label if label.present? && !label.include?(".")
      end

      def classify(host)
        name = hostname(host)
        return [ :apex, nil ] if name == apex || name == "www.#{apex}"

        label = subdomain(name)
        return [ :unknown, nil ] unless label
        return [ :admin, nil ] if label == "admin"
        return [ :reserved, label ] if RESERVED.include?(label)
        return [ :tenant, label ] if label.match?(/\A#{LABEL}\z/)

        [ :unknown, nil ]
      end
  end
end
