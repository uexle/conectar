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

ActiveRecord::Schema[8.1].define(version: 2026_10_04_220000) do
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
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["identifier"], name: "index_organizations_groups_on_identifier", unique: true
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

  create_table "organizations_model_attributes", force: :cascade do |t|
    t.datetime "applied_at"
    t.string "cardinality"
    t.datetime "created_at", null: false
    t.json "enum_values"
    t.string "identifier", null: false
    t.string "kind", null: false
    t.integer "model_id", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.integer "related_model_id"
    t.boolean "required", default: false, null: false
    t.boolean "unique", default: false, null: false
    t.datetime "updated_at", null: false
    t.index ["model_id", "identifier"], name: "index_organizations_model_attributes_on_model_id_and_identifier", unique: true
    t.index ["model_id"], name: "index_organizations_model_attributes_on_model_id"
    t.index ["related_model_id"], name: "index_organizations_model_attributes_on_related_model_id"
  end

  create_table "organizations_models", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "identifier", null: false
    t.string "name", null: false
    t.boolean "owned", default: false, null: false
    t.string "physical_table_name"
    t.integer "project_id", null: false
    t.string "publication_error"
    t.string "publication_status", default: "draft", null: false
    t.datetime "published_at"
    t.datetime "updated_at", null: false
    t.index ["project_id", "identifier"], name: "index_organizations_models_on_project_id_and_identifier", unique: true
    t.index ["project_id"], name: "index_organizations_models_on_project_id"
    t.index ["publication_status"], name: "index_organizations_models_on_publication_status"
  end

  create_table "organizations_projects", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "identifier", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["identifier"], name: "index_organizations_projects_on_identifier", unique: true
  end

  create_table "organizations_roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "identifier", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["identifier"], name: "index_organizations_roles_on_identifier", unique: true
  end

  create_table "organizations_sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.integer "organizations_user_id", null: false
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.index ["organizations_user_id"], name: "index_organizations_sessions_on_organizations_user_id"
  end

  create_table "organizations_users", force: :cascade do |t|
    t.string "appearance", default: "system", null: false
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.string "locale"
    t.string "password_digest", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_organizations_users_on_email", unique: true
  end

  add_foreign_key "organizations_group_roles", "organizations_groups", column: "group_id"
  add_foreign_key "organizations_model_attributes", "organizations_models", column: "model_id"
  add_foreign_key "organizations_model_attributes", "organizations_models", column: "related_model_id"
  add_foreign_key "organizations_models", "organizations_projects", column: "project_id"
  add_foreign_key "organizations_group_roles", "organizations_roles", column: "role_id"
  add_foreign_key "organizations_memberships", "organizations_groups", column: "group_id"
  add_foreign_key "organizations_memberships", "organizations_users"
  add_foreign_key "organizations_permissions", "organizations_roles", column: "role_id"
  add_foreign_key "organizations_sessions", "organizations_users"
end
