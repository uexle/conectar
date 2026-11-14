class Organizations::HandoffConsumption < Tenancy::Record
  def self.claim(jti, expires_at:)
    jti_bind = ActiveRecord::Relation::QueryAttribute.new("jti", jti, type_for_attribute("jti"))
    expiry_bind = ActiveRecord::Relation::QueryAttribute.new("expires_at", expires_at, type_for_attribute("expires_at"))
    with_connection do |connection|
      # Use the same statement for rejection, without inserting anything for an unverified proof.
      # The unique index arbitrates replay across separate SQLite connections.
      connection.exec_update(<<~SQL, "Claim handoff", [ jti_bind, expiry_bind ]) == 1
        INSERT INTO organizations_handoff_consumptions (jti, expires_at)
        SELECT ?1, ?2 WHERE ?1 IS NOT NULL
        ON CONFLICT (jti) DO NOTHING
      SQL
    end
  end

  def self.purge_expired
    where(expires_at: ..Time.current).delete_all
  end
end
