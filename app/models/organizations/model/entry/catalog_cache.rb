# Uma classe de registro imutável por (tenant, modelo, versão do catálogo). A versão vem do
# `schema_model` que o chamador já carregou (`catalog_version`), então um acerto não consulta nada. Só
# a versão mais recente de cada modelo fica guardada: leitores que já seguram a anterior continuam com
# ela, e o coletor a leva quando eles terminam. A montagem é serializada; a leitura não.
module Organizations::Model::Entry::CatalogCache
  Cached = Data.define(:version, :klass, :name)

  LOCK = Monitor.new
  @classes = Concurrent::Map.new
  @building = {}

  class << self
    # `name` é o da constante `Entry::<Tenant><Tabela>`: o Active Storage e `entry_attachment`
    # resolvem a classe por ele, então a constante aponta sempre para a versão vigente.
    def fetch(tenant, schema_model, name)
      key = [ tenant.to_s, schema_model.id ]
      version = schema_model.catalog_version
      cached = @classes[key]
      return cached.klass if cached && cached.version >= version

      LOCK.synchronize do
        cached = @classes[key]
        return cached.klass if cached && cached.version >= version
        # Relações cíclicas (A ↔ B, A → A) voltam aqui durante a montagem: devolve a classe em curso.
        return @building[key] if @building.key?(key)

        klass = @building[key] = build(name)
        begin
          yield klass
          silence_warnings { Organizations::Model::Entry.const_set(name, klass) }
          @classes[key] = Cached.new(version:, klass:, name:)
        ensure
          @building.delete(key)
        end
        klass
      end
    end

    # Uma classe vazia com o nome da constante, ainda sem catálogo: `Entry.fresh_for` a usa sozinha
    # (a publicação lê no meio de uma transação que pode desfazer-se e não deixa nada para os outros).
    def build(name)
      full_name = "#{Organizations::Model::Entry.name}::#{name}"
      Class.new(Organizations::Model::Entry).tap do |klass|
        klass.define_singleton_method(:name) { full_name }
        klass.define_singleton_method(:to_s) { full_name }
      end
    end

    # O tenant foi apagado: um com o mesmo slug (e os mesmos ids de modelo) não pode herdar classes.
    def evict_tenant(tenant)
      LOCK.synchronize do
        @classes.each_pair do |key, cached|
          next unless key.first == tenant.to_s

          @classes.delete(key)
          remove_constant(cached.name)
        end
      end
    end

    def clear
      LOCK.synchronize do
        @classes.each_value { |cached| remove_constant(cached.name) }
        @classes.clear
      end
    end

    private
    def remove_constant(name)
      entry = Organizations::Model::Entry
      entry.send(:remove_const, name) if entry.const_defined?(name, false)
    end
  end
end
