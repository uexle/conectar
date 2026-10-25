namespace :tenants do
  desc "Restore a tenant from one of its snapshots (SLUG=acme SNAPSHOT=storage/backups/tenants/acme/...)"
  task restore: :environment do
    slug, snapshot = ENV.values_at("SLUG", "SNAPSHOT")
    abort "Usage: bin/rails tenants:restore SLUG=acme SNAPSHOT=storage/backups/tenants/acme/<timestamp>" if slug.blank? || snapshot.blank?

    Tenancy::Snapshot.restore(slug, snapshot)
    puts "Restored #{slug} from #{snapshot}"
  end
end
