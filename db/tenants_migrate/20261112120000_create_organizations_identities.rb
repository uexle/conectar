class CreateOrganizationsIdentities < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_identities do |t|
      t.references :organizations_user, null: false, foreign_key: true
      t.string :provider, null: false
      t.string :uid, null: false
      t.timestamps

      t.index %i[ provider uid ], unique: true
      t.index %i[ organizations_user_id provider ], unique: true
    end
  end
end
