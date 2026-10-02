# Solid Cache (and other stores) share one process-wide backend. Namespace every
# key with the current tenant so org A never hits org B's entries.
#
# Do not constantize Tenancy::* at file load or in after_initialize — that path
# runs during assets:precompile before app/ is available (see PR #67). The
# callable only resolves Tenancy::CacheNamespace on each cache read/write.
Rails.application.config.after_initialize do
  Rails.cache.options[:namespace] = -> { Tenancy::CacheNamespace.call }
end

Rails.application.config.to_prepare do
  next unless Rails.cache.respond_to?(:options)

  Rails.cache.options[:namespace] = -> { Tenancy::CacheNamespace.call }
end
