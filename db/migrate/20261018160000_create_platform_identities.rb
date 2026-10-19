class CreatePlatformIdentities < ActiveRecord::Migration[8.1]
  def change
    create_table :platform_identities do |t|
      t.references :platform_user, null: false, foreign_key: true
      t.string :provider, null: false
      t.string :uid, null: false

      t.timestamps
    end
    add_index :platform_identities, %i[ provider uid ], unique: true
  end
end
