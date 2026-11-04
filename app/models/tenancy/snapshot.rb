# Cópia de segurança do banco de um tenant: tirar, listar, podar e restaurar. Não sabe que banco é:
# o que é de cada adapter fica numa estratégia (`Tenancy::Snapshot::Sqlite`). Outro banco de tenant
# (ex.: Postgres com pg_dump/pg_restore) é uma estratégia nova em `strategy_for`; o resto não muda.
class Tenancy::Snapshot
  KEEP = 4

  mattr_accessor :root, default: Rails.root.join("storage/backups/tenants")

  class << self
    # Grava `{root}/{tenant}/{timestamp UTC}` e poda as antigas. Devolve o caminho.
    def take(tenant)
      path = directory(tenant).join(Time.current.utc.strftime("%Y%m%dT%H%M%S%6NZ"))
      FileUtils.mkdir_p(path.dirname)
      Tenancy::Record.with_tenant(tenant) { strategy.dump(path) }
      prune(tenant)
      path
    end

    # Só aceita uma cópia do próprio tenant; qualquer outro caminho levanta antes de tocar o banco.
    def restore(tenant, path)
      path = Pathname(path).expand_path
      raise ArgumentError, "#{path} is not a snapshot of tenant #{tenant.inspect}" unless all(tenant).include?(path)

      Tenancy::Record.with_tenant(tenant, prohibit_shard_swapping: false) { strategy.restore(path) }
    end

    # Da mais antiga para a mais recente.
    def all(tenant)
      directory(tenant).glob("*").sort
    end

    def prune(tenant)
      all(tenant)[0...-KEEP].each { |path| FileUtils.rm_f(path) }
    end

    def strategy_for(adapter)
      case adapter
      when "sqlite3" then Sqlite
      else raise NotImplementedError, "No tenant snapshot strategy for the #{adapter.inspect} adapter"
      end
    end

    private
    def directory(tenant)
      Tenancy::Record.tenanted_root_config.config_adapter.validate_tenant_name(tenant.to_s)
      Pathname(root).join(tenant.to_s)
    end

    def strategy
      strategy_for(Tenancy::Record.tenanted_root_config.adapter)
    end
  end
end
