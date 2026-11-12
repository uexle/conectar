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

ActiveRecord::Schema[8.1].define(version: 2026_11_12_120000) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "platform_audit_events", force: :cascade do |t|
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
    t.integer "organization_id"
    t.datetime "created_at", null: false
    t.index ["action", "created_at"], name: "index_platform_audit_events_on_action_and_created_at"
    t.index ["actor_type", "actor_id"], name: "index_platform_audit_events_on_actor_type_and_actor_id"
    t.index ["auditable_type", "auditable_id"], name: "index_platform_audit_events_on_auditable_type_and_auditable_id"
    t.index ["created_at"], name: "index_platform_audit_events_on_created_at"
    t.index ["organization_id"], name: "index_platform_audit_events_on_organization_id"
  end

  create_table "platform_email_codes", force: :cascade do |t|
    t.integer "user_id"
    t.string "purpose", null: false
    t.string "email", null: false
    t.string "code_digest", null: false
    t.json "payload", default: {}, null: false
    t.datetime "expires_at", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "consumed_at"
    t.string "ip_address"
    t.datetime "created_at", null: false
    t.index ["email", "purpose"], name: "index_platform_email_codes_on_email_and_purpose"
    t.index ["user_id", "purpose"], name: "index_platform_email_codes_on_user_id_and_purpose"
  end

  create_table "platform_google_intents", force: :cascade do |t|
    t.string "slug", null: false
    t.string "purpose", null: false
    t.string "token_digest", null: false
    t.string "challenge", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_platform_google_intents_on_expires_at"
    t.index ["token_digest"], name: "index_platform_google_intents_on_token_digest", unique: true
  end

  create_table "platform_group_roles", force: :cascade do |t|
    t.integer "group_id", null: false
    t.integer "role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id", "role_id"], name: "index_platform_group_roles_on_group_id_and_role_id", unique: true
    t.index ["group_id"], name: "index_platform_group_roles_on_group_id"
    t.index ["role_id"], name: "index_platform_group_roles_on_role_id"
  end

  create_table "platform_groups", force: :cascade do |t|
    t.string "identifier", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "restricted", default: false, null: false
    t.string "name", null: false
    t.index ["identifier"], name: "index_platform_groups_on_identifier", unique: true
  end

  create_table "platform_handoff_intents", force: :cascade do |t|
    t.integer "platform_session_id", null: false
    t.string "slug", null: false
    t.string "start_token_digest", null: false
    t.string "intent_token_digest"
    t.string "challenge"
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_platform_handoff_intents_on_expires_at"
    t.index ["intent_token_digest"], name: "index_platform_handoff_intents_on_intent_token_digest", unique: true
    t.index ["platform_session_id"], name: "index_platform_handoff_intents_on_platform_session_id"
    t.index ["start_token_digest"], name: "index_platform_handoff_intents_on_start_token_digest", unique: true
  end

  create_table "platform_identities", force: :cascade do |t|
    t.integer "platform_user_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["platform_user_id"], name: "index_platform_identities_on_platform_user_id"
    t.index ["provider", "uid"], name: "index_platform_identities_on_provider_and_uid", unique: true
  end

  create_table "platform_mail_deliveries", force: :cascade do |t|
    t.string "mailer", null: false
    t.string "subject"
    t.string "to_address", null: false
    t.string "status", null: false
    t.string "error_class"
    t.text "error_message"
    t.string "message_id"
    t.string "request_id"
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_platform_mail_deliveries_on_created_at"
    t.index ["status"], name: "index_platform_mail_deliveries_on_status"
  end

  create_table "platform_memberships", force: :cascade do |t|
    t.integer "platform_user_id", null: false
    t.integer "group_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_platform_memberships_on_group_id"
    t.index ["platform_user_id", "group_id"], name: "index_platform_memberships_on_platform_user_id_and_group_id", unique: true
    t.index ["platform_user_id"], name: "index_platform_memberships_on_platform_user_id"
  end

  create_table "platform_organizations", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "plan", default: "test", null: false
    t.string "status", default: "requested", null: false
    t.integer "created_by_platform_user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "retry_available_at"
    t.string "provisioning_phase"
    t.datetime "ready_at"
    t.integer "welcome_views", default: 0, null: false
    t.index ["created_by_platform_user_id"], name: "index_platform_organizations_on_created_by_platform_user_id", unique: true
    t.index ["slug"], name: "index_platform_organizations_on_slug", unique: true
  end

  create_table "platform_permissions", force: :cascade do |t|
    t.integer "role_id", null: false
    t.string "resource", null: false
    t.string "action", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["role_id", "resource", "action"], name: "index_platform_permissions_on_role_id_and_resource_and_action", unique: true
    t.index ["role_id"], name: "index_platform_permissions_on_role_id"
  end

  create_table "platform_roles", force: :cascade do |t|
    t.string "identifier", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name", null: false
    t.index ["identifier"], name: "index_platform_roles_on_identifier", unique: true
  end

  create_table "platform_sessions", force: :cascade do |t|
    t.integer "platform_user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "authenticated_at", null: false
    t.index ["platform_user_id"], name: "index_platform_sessions_on_platform_user_id"
  end

  create_table "platform_settings", force: :cascade do |t|
    t.string "key", null: false
    t.json "value", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_platform_settings_on_key", unique: true
  end

  create_table "platform_users", force: :cascade do |t|
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.string "email", null: false
    t.string "password_digest"
    t.string "locale"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "appearance", default: "system", null: false
    t.datetime "email_verified_at"
    t.string "grid_density", default: "standard", null: false
    t.index ["email"], name: "index_platform_users_on_email", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "platform_email_codes", "platform_users", column: "user_id"
  add_foreign_key "platform_group_roles", "platform_groups", column: "group_id"
  add_foreign_key "platform_group_roles", "platform_roles", column: "role_id"
  add_foreign_key "platform_handoff_intents", "platform_sessions", on_delete: :cascade
  add_foreign_key "platform_identities", "platform_users"
  add_foreign_key "platform_memberships", "platform_groups", column: "group_id"
  add_foreign_key "platform_memberships", "platform_users"
  add_foreign_key "platform_organizations", "platform_users", column: "created_by_platform_user_id"
  add_foreign_key "platform_permissions", "platform_roles", column: "role_id"
  add_foreign_key "platform_sessions", "platform_users"
end
