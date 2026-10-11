class Organizations::CatalogSlug
  MAX_LENGTH = 64
  STEM_LENGTH = 48
  TOKEN_LENGTH = 6

  def self.from(name, fallback: "item")
    slug = name.to_s.parameterize(separator: "_")
    slug = fallback if slug.blank?
    slug = "x#{slug}" unless slug.match?(/\A[a-z]/)
    slug = "#{slug}x" if slug.length < 2
    slug[0, STEM_LENGTH]
  end

  def self.token
    SecureRandom.base36(TOKEN_LENGTH)
  end

  def self.unique(base, reserved: [], taken: ->(_candidate) { false })
    n = 1
    loop do
      suffix = n == 1 ? "" : "_#{n}"
      stem = "#{base[0, MAX_LENGTH - suffix.length]}#{suffix}"
      candidate = avoid_reserved(stem, reserved)[0, MAX_LENGTH]
      return candidate unless taken.call(candidate)

      n += 1
    end
  end

  def self.avoid_reserved(candidate, reserved)
    return candidate unless reserved.include?(candidate)

    "field_#{candidate}"[0, MAX_LENGTH]
  end
  private_class_method :avoid_reserved
end
