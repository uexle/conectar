# Published models are physical tables `p<project>_<model>` in each tenant (Organizations::Model).
# Every new tenant loads db/tenants_schema.rb, so a dump from a development tenant must leave them out.
ActiveSupport.on_load(:active_record) do
  ActiveRecord::SchemaDumper.ignore_tables << /\Ap\d+_/
end
