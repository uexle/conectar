# Impressão de um texto que não pode ficar legível no evento: o e-mail digitado num login falhado
# pode ser uma senha no campo errado. HMAC com chave derivada do `secret_key_base`: estável para
# agrupar tentativas do mesmo alvo e inútil sem a chave.
class Audit::Fingerprint
  def self.of(text)
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.key_generator.generate_key("audit fingerprint"), text.to_s.strip.downcase).first(32)
  end
end
