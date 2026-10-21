# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_10_21_224100) do
  create_table "access_settings", force: :cascade do |t|
    t.boolean "jwt_enabled", default: true, null: false
    t.boolean "basic_enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "organizations_audit_events", force: :cascade do |t|
    t.string "action", null: false
    t.string "category", null: false
    t.string "outcome", default: "success", null: false
    t.string "source"
    t.string "actor_type"
    t.integer "actor_id"
    t.string "actor_label"
    t.string "auditable_type"
    t.integer "auditable_id"
    t.string "auditable_label"
    t.json "diff"
    t.json "metadata"
    t.string "request_id"
    t.string "ip_address"
    t.datetime "created_at", null: false
    t.index ["action", "created_at"], name: "index_organizations_audit_events_on_action_and_created_at"
    t.index ["actor_type", "actor_id"], name: "index_organizations_audit_events_on_actor_type_and_actor_id"
    t.index ["auditable_type", "auditable_id"], name: "index_organizations_audit_events_on_auditable"
    t.index ["created_at"], name: "index_organizations_audit_events_on_created_at"
  end

  create_table "organizations_email_codes", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "purpose", null: false
    t.string "email", null: false
    t.string "code_digest", null: false
    t.json "payload", default: {}, null: false
    t.datetime "expires_at", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "consumed_at"
    t.string "ip_address"
    t.datetime "created_at", null: false
    t.index ["user_id", "purpose"], name: "index_organizations_email_codes_on_user_id_and_purpose"
  end

  create_table "organizations_group_roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "group_id", null: false
    t.integer "role_id", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id", "role_id"], name: "index_organizations_group_roles_on_group_id_and_role_id", unique: true
    t.index ["group_id"], name: "index_organizations_group_roles_on_group_id"
    t.index ["role_id"], name: "index_organizations_group_roles_on_role_id"
  end

  create_table "organizations_groups", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "identifier", null: false
    t.datetime "updated_at", null: false
    t.string "name", null: false
    t.index ["identifier"], name: "index_organizations_groups_on_identifier", unique: true
  end

  create_table "organizations_mail_deliveries", force: :cascade do |t|
    t.string "mailer", null: false
    t.string "subject"
    t.string "to_address", null: false
    t.string "status", null: false
    t.string "error_class"
    t.text "error_message"
    t.string "message_id"
    t.string "request_id"
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_organizations_mail_deliveries_on_created_at"
    t.index ["status"], name: "index_organizations_mail_deliveries_on_status"
  end

  create_table "organizations_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "group_id", null: false
    t.integer "organizations_user_id", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_organizations_memberships_on_group_id"
    t.index ["organizations_user_id", "group_id"], name: "index_organizations_memberships_on_user_and_group", unique: true
    t.index ["organizations_user_id"], name: "index_organizations_memberships_on_organizations_user_id"
  end

  create_table "organizations_model_attributes", force: :cascade do |t|
    t.integer "model_id", null: false
    t.string "name", null: false
    t.string "identifier", null: false
    t.string "kind", null: false
    t.boolean "required", default: false, null: false
    t.boolean "unique", default: false, null: false
    t.integer "position", default: 0, null: false
    t.integer "related_model_id"
    t.string "cardinality"
    t.json "enum_values"
    t.datetime "applied_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "junction_model_id"
    t.json "applied_shape"
    t.string "default_value"
    t.string "backfill_value"
    t.index ["junction_model_id"], name: "index_organizations_model_attributes_on_junction_model_id"
    t.index ["model_id", "identifier"], name: "idx_on_model_id_identifier_6c6a35b9c0", unique: true
    t.index ["model_id"], name: "index_organizations_model_attributes_on_model_id"
    t.index ["related_model_id"], name: "index_organizations_model_attributes_on_related_model_id"
  end

  create_table "organizations_model_unique_key_members", force: :cascade do |t|
    t.integer "unique_key_id", null: false
    t.integer "model_attribute_id", null: false
    t.integer "position", default: 0, null: false
    t.index ["model_attribute_id"], name: "idx_unique_key_members_on_attribute"
    t.index ["unique_key_id", "model_attribute_id"], name: "idx_unique_key_members_on_key_and_attribute", unique: true
    t.index ["unique_key_id"], name: "idx_unique_key_members_on_key"
  end

  create_table "organizations_model_unique_keys", force: :cascade do |t|
    t.integer "model_id", null: false
    t.integer "position", default: 0, null: false
    t.datetime "applied_at"
    t.datetime "removal_requested_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["model_id"], name: "index_organizations_model_unique_keys_on_model_id"
  end

  create_table "organizations_models", force: :cascade do |t|
    t.integer "project_id", null: false
    t.string "name", null: false
    t.string "identifier", null: false
    t.boolean "owned", default: false, null: false
    t.string "publication_status", default: "draft", null: false
    t.datetime "published_at"
    t.string "physical_table_name"
    t.string "publication_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "junction", default: false, null: false
    t.index ["junction"], name: "index_organizations_models_on_junction"
    t.index ["project_id", "identifier"], name: "index_organizations_models_on_project_id_and_identifier", unique: true
    t.index ["project_id"], name: "index_organizations_models_on_project_id"
    t.index ["publication_status"], name: "index_organizations_models_on_publication_status"
  end

  create_table "organizations_permissions", force: :cascade do |t|
    t.string "action", null: false
    t.datetime "created_at", null: false
    t.string "project", null: false
    t.string "resource", null: false
    t.integer "role_id", null: false
    t.string "scope", null: false
    t.datetime "updated_at", null: false
    t.index ["role_id", "project", "resource", "action", "scope"], name: "index_organizations_permissions_unique", unique: true
    t.index ["role_id"], name: "index_organizations_permissions_on_role_id"
  end

  create_table "organizations_projects", force: :cascade do |t|
    t.string "name", null: false
    t.string "identifier", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["identifier"], name: "index_organizations_projects_on_identifier", unique: true
  end

  create_table "organizations_roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "identifier", null: false
    t.datetime "updated_at", null: false
    t.string "name", null: false
    t.index ["identifier"], name: "index_organizations_roles_on_identifier", unique: true
  end

  create_table "organizations_sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.integer "organizations_user_id", null: false
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.datetime "last_seen_at", null: false
    t.datetime "authenticated_at", null: false
    t.index ["organizations_user_id"], name: "index_organizations_sessions_on_organizations_user_id"
  end

  create_table "organizations_users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.string "password_digest"
    t.datetime "updated_at", null: false
    t.string "locale"
    t.string "appearance", default: "system", null: false
    t.datetime "email_verified_at"
    t.index ["email"], name: "index_organizations_users_on_email", unique: true
  end

  create_table "p48_anexos", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "owned_by_id"
    t.index ["owned_by_id"], name: "index_p48_anexos_on_owned_by_id"
  end

  create_table "p48_anot", force: :cascade do |t|
    t.text "nome", null: false
    t.integer "ident"
    t.integer "owned_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "novo"
    t.index ["ident"], name: "index_p48_anot_on_ident", unique: true
    t.index ["owned_by_id"], name: "index_p48_anot_on_owned_by_id"
  end

  create_table "p48_linhas", force: :cascade do |t|
    t.integer "anot_id", null: false
    t.integer "owned_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "enum"
    t.index ["owned_by_id"], name: "index_p48_linhas_on_owned_by_id"
  end

  create_table "p48_link_gygn0h", force: :cascade do |t|
    t.integer "pagina_id", null: false
    t.integer "pagina_2_id", null: false
    t.integer "owned_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["owned_by_id"], name: "index_p48_link_gygn0h_on_owned_by_id"
  end

  create_table "p48_pagina_dsbqfj", force: :cascade do |t|
    t.integer "owned_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "nome"
    t.index ["owned_by_id"], name: "index_p48_pagina_dsbqfj_on_owned_by_id"
  end

  create_table "p48_teste_rccpw2", force: :cascade do |t|
    t.integer "owned_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["owned_by_id"], name: "index_p48_teste_rccpw2_on_owned_by_id"
  end

  add_foreign_key "organizations_email_codes", "organizations_users", column: "user_id"
  add_foreign_key "organizations_group_roles", "organizations_groups", column: "group_id"
  add_foreign_key "organizations_group_roles", "organizations_roles", column: "role_id"
  add_foreign_key "organizations_memberships", "organizations_groups", column: "group_id"
  add_foreign_key "organizations_memberships", "organizations_users"
  add_foreign_key "organizations_model_attributes", "organizations_models", column: "junction_model_id"
  add_foreign_key "organizations_model_attributes", "organizations_models", column: "model_id"
  add_foreign_key "organizations_model_attributes", "organizations_models", column: "related_model_id"
  add_foreign_key "organizations_model_unique_key_members", "organizations_model_attributes", column: "model_attribute_id"
  add_foreign_key "organizations_model_unique_key_members", "organizations_model_unique_keys", column: "unique_key_id"
  add_foreign_key "organizations_model_unique_keys", "organizations_models", column: "model_id"
  add_foreign_key "organizations_models", "organizations_projects", column: "project_id"
  add_foreign_key "organizations_permissions", "organizations_roles", column: "role_id"
  add_foreign_key "organizations_sessions", "organizations_users"
  add_foreign_key "p48_anexos", "organizations_users", column: "owned_by_id"
  add_foreign_key "p48_anot", "organizations_users", column: "owned_by_id"
  add_foreign_key "p48_linhas", "organizations_users", column: "owned_by_id"
  add_foreign_key "p48_link_gygn0h", "organizations_users", column: "owned_by_id"
  add_foreign_key "p48_pagina_dsbqfj", "organizations_users", column: "owned_by_id"
  add_foreign_key "p48_teste_rccpw2", "organizations_users", column: "owned_by_id"
end
