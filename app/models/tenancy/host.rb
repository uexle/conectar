class Tenancy::Host
  RESERVED = %w[
    www admin app api mail status support help docs static assets cdn pages raspberry dashboard
  ].freeze

  # Same shape as Platform::Organization::SLUG_FORMAT, without anchors — classify and
  # HostAuthorization both rely on this. Rails wraps config.hosts Regexps with \A...\z.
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

    def www?(host)
      hostname(host) == "www.#{apex}"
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

    # Apex + one label in slug format (admin, reserved, tenants). Does not read the DB —
    # organization existence stays in Tenancy::HostConstraint. Regexp must not include \A/\z.
    # production.rb duplicates this pattern inline (boot must not autoload app/).
    def host_authorization_entries(apex: self.apex)
      [
        apex,
        /#{LABEL}\.#{Regexp.escape(apex)}/
      ]
    end

    private
      def hostname(host)
        host.to_s.downcase.split(":").first
      end

      def classify(host)
        name = hostname(host)
        return [ :apex, nil ] if name == apex || name == "www.#{apex}"

        suffix = ".#{apex}"
        return [ :unknown, nil ] unless name.end_with?(suffix)

        label = name.delete_suffix(suffix)
        return [ :unknown, nil ] if label.blank? || label.include?(".")
        return [ :admin, nil ] if label == "admin"
        return [ :reserved, label ] if RESERVED.include?(label)
        return [ :tenant, label ] if label.match?(/\A#{LABEL}\z/)

        [ :unknown, nil ]
      end
  end
end
