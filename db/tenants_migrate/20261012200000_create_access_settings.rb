class CreateAccessSettings < ActiveRecord::Migration[8.1]
  def up
    create_table :access_settings do |t|
      t.boolean :jwt_enabled, null: false, default: true
      t.boolean :basic_enabled, null: false, default: true
      t.timestamps
    end

    now = Time.current.to_fs(:db)
    execute <<~SQL
      INSERT INTO access_settings (jwt_enabled, basic_enabled, created_at, updated_at)
      SELECT 1, 1, '#{now}', '#{now}'
      WHERE NOT EXISTS (SELECT 1 FROM access_settings)
    SQL
  end

  def down
    drop_table :access_settings
  end
end
