class CreatePlatformHandoffIntents < ActiveRecord::Migration[8.1]
  def change
    create_table :platform_handoff_intents do |t|
      t.references :platform_session, null: false, foreign_key: { on_delete: :cascade }
      t.string :slug, null: false
      t.string :start_token_digest, null: false, index: { unique: true }
      t.string :intent_token_digest, index: { unique: true }
      t.string :challenge
      t.datetime :expires_at, null: false, index: true
      t.timestamps
    end
  end
end
