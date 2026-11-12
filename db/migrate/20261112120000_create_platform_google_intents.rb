class CreatePlatformGoogleIntents < ActiveRecord::Migration[8.1]
  def change
    create_table :platform_google_intents do |t|
      t.string :slug, null: false
      t.string :purpose, null: false
      t.string :token_digest, null: false, index: { unique: true }
      t.string :challenge, null: false
      t.datetime :expires_at, null: false, index: true
      t.timestamps
    end
  end
end
