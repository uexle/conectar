# Estratégia SQLite do `Tenancy::Snapshot`; roda dentro do tenant. As duas pontas são online:
# `VACUUM INTO` lê numa transação (cópia consistente com o WAL em uso) e a backup API do SQLite
# escreve sobre o banco aberto com lock, então nenhuma conexão fica presa ao arquivo antigo.
module Tenancy::Snapshot::Sqlite
  extend self

  def dump(path)
    connection.execute("VACUUM INTO #{connection.quote(path.to_s)}")
  end

  def restore(path)
    source = SQLite3::Database.new(path.to_s, readonly: true)
    backup = SQLite3::Backup.new(connection.raw_connection, "main", source, "main")
    backup.step(-1)
    backup.finish
    # O pool refeito relê o schema e confere migrações pendentes (cópia de antes de uma migração).
    Tenancy::Record.remove_connection
  ensure
    source&.close
  end

  private
  def connection
    Tenancy::Record.lease_connection
  end
end
