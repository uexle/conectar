# Falhas repetidas do mesmo IP e alvo na mesma janela viram poucos eventos, não um por tentativa
# (um ataque inundaria a trilha, que é só acréscimo): grava a 1.ª, a 2.ª, a 4.ª, a 8.ª… com o total
# em `metadata.count`. O contador vive no `Rails.cache` e expira com a janela.
class Audit::Burst
  WINDOW = 3.minutes

  def self.record(trail:, action:, key:, metadata: {}, **options)
    count = hit(trail, action, key)
    return unless record?(count)

    Audit::Recorder.record(trail:, action:, metadata: metadata.merge(count:), strict: false, **options)
  end

  def self.record?(count) = count == 1 || (count & (count - 1)).zero?

  def self.hit(trail, action, key)
    cache_key = [ "audit-burst", trail.name, action, Digest::SHA256.hexdigest(Array(key).join(":")) ].join(":")
    Rails.cache.write(cache_key, 0, expires_in: WINDOW, unless_exist: true)
    (Rails.cache.increment(cache_key, 1, expires_in: WINDOW) || 1).to_i
  end
  private_class_method :hit
end
