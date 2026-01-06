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

ActiveRecord::Schema[8.1].define(version: 2026_01_06_203106) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "cargos", force: :cascade do |t|
    t.string "color", default: "success"
    t.datetime "created_at", null: false
    t.string "name"
    t.datetime "updated_at", null: false
  end

  create_table "employee_group_employees", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "employee_group_id", null: false
    t.bigint "employee_id", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_group_id", "employee_id"], name: "idx_on_employee_group_id_employee_id_e5f78bfea6", unique: true
    t.index ["employee_group_id"], name: "index_employee_group_employees_on_employee_group_id"
    t.index ["employee_id"], name: "index_employee_group_employees_on_employee_id"
  end

  create_table "employee_groups", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.string "invite_token"
    t.string "name"
    t.bigint "owner_id", null: false
    t.datetime "updated_at", null: false
    t.index ["invite_token"], name: "index_employee_groups_on_invite_token", unique: true
    t.index ["owner_id"], name: "index_employee_groups_on_owner_id"
  end

  create_table "topic_attachments", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "topic_uid"
    t.bigint "trail_id", null: false
    t.datetime "updated_at", null: false
    t.index ["trail_id"], name: "index_topic_attachments_on_trail_id"
  end

  create_table "topic_exercise_attempts", force: :cascade do |t|
    t.integer "correct_answers"
    t.datetime "created_at", null: false
    t.integer "score"
    t.bigint "topic_exercise_id", null: false
    t.integer "total_questions"
    t.datetime "updated_at", null: false
    t.jsonb "user_answers", default: {}
    t.bigint "user_id", null: false
    t.integer "wrong_answers"
    t.index ["topic_exercise_id", "user_id"], name: "index_topic_exercise_attempts_unique", unique: true
    t.index ["topic_exercise_id"], name: "index_topic_exercise_attempts_on_topic_exercise_id"
    t.index ["user_id"], name: "index_topic_exercise_attempts_on_user_id"
  end

  create_table "topic_exercises", force: :cascade do |t|
    t.string "content"
    t.datetime "created_at", null: false
    t.bigint "owner_id", null: false
    t.jsonb "result", default: {}
    t.string "subject"
    t.string "topic_uid", null: false
    t.bigint "trail_id", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_id"], name: "index_topic_exercises_on_owner_id"
    t.index ["trail_id", "topic_uid"], name: "index_topic_exercises_on_trail_id_and_topic_uid", unique: true
    t.index ["trail_id"], name: "index_topic_exercises_on_trail_id"
  end

  create_table "topic_point_explanations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.jsonb "explicacao", default: {}
    t.string "ponto", null: false
    t.bigint "topic_summary_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["topic_summary_id", "user_id", "ponto"], name: "index_topic_point_explanations_unique", unique: true
    t.index ["topic_summary_id"], name: "index_topic_point_explanations_on_topic_summary_id"
    t.index ["user_id"], name: "index_topic_point_explanations_on_user_id"
  end

  create_table "topic_summaries", force: :cascade do |t|
    t.string "content"
    t.datetime "created_at", null: false
    t.text "observations"
    t.bigint "owner_id", null: false
    t.jsonb "result", default: {}
    t.string "size"
    t.string "subject"
    t.string "topic_uid", null: false
    t.bigint "trail_id", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_id"], name: "index_topic_summaries_on_owner_id"
    t.index ["trail_id", "topic_uid"], name: "index_topic_summaries_on_trail_id_and_topic_uid", unique: true
    t.index ["trail_id"], name: "index_topic_summaries_on_trail_id"
  end

  create_table "topic_summary_attempts", force: :cascade do |t|
    t.integer "correct_answers"
    t.datetime "created_at", null: false
    t.bigint "topic_summary_id", null: false
    t.integer "total_questions"
    t.datetime "updated_at", null: false
    t.jsonb "user_answers", default: {}
    t.bigint "user_id", null: false
    t.index ["topic_summary_id", "user_id"], name: "index_topic_summary_attempts_unique", unique: true
    t.index ["topic_summary_id"], name: "index_topic_summary_attempts_on_topic_summary_id"
    t.index ["user_id"], name: "index_topic_summary_attempts_on_user_id"
  end

  create_table "trail_dones", force: :cascade do |t|
    t.string "code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_trail_dones_on_user_id"
  end

  create_table "trail_employee_groups", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "employee_group_id", null: false
    t.bigint "trail_id", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_group_id"], name: "index_trail_employee_groups_on_employee_group_id"
    t.index ["trail_id", "employee_group_id"], name: "index_trail_employee_groups_on_trail_id_and_employee_group_id", unique: true
    t.index ["trail_id"], name: "index_trail_employee_groups_on_trail_id"
  end

  create_table "trail_employees", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "employee_id", null: false
    t.bigint "trail_id", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_id"], name: "index_trail_employees_on_employee_id"
    t.index ["trail_id", "employee_id"], name: "index_trail_employees_on_trail_id_and_employee_id", unique: true
    t.index ["trail_id"], name: "index_trail_employees_on_trail_id"
  end

  create_table "trails", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.bigint "owner_id", null: false
    t.boolean "published", default: false
    t.jsonb "steps", default: "[]", null: false
    t.datetime "summaries_generated_at"
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_id"], name: "index_trails_on_owner_id"
    t.index ["published"], name: "index_trails_on_published"
  end

  create_table "users", force: :cascade do |t|
    t.bigint "cargo_id"
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.integer "experience", default: 0, null: false
    t.string "name"
    t.string "phone"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.integer "role", default: 0
    t.datetime "updated_at", null: false
    t.integer "user_type", default: 1
    t.index ["cargo_id"], name: "index_users_on_cargo_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "employee_group_employees", "employee_groups"
  add_foreign_key "employee_group_employees", "users", column: "employee_id"
  add_foreign_key "employee_groups", "users", column: "owner_id"
  add_foreign_key "topic_attachments", "trails"
  add_foreign_key "topic_exercise_attempts", "topic_exercises"
  add_foreign_key "topic_exercise_attempts", "users"
  add_foreign_key "topic_exercises", "trails"
  add_foreign_key "topic_exercises", "users", column: "owner_id"
  add_foreign_key "topic_point_explanations", "topic_summaries"
  add_foreign_key "topic_point_explanations", "users"
  add_foreign_key "topic_summaries", "trails"
  add_foreign_key "topic_summaries", "users", column: "owner_id"
  add_foreign_key "topic_summary_attempts", "topic_summaries"
  add_foreign_key "topic_summary_attempts", "users"
  add_foreign_key "trail_dones", "users"
  add_foreign_key "trail_employee_groups", "employee_groups"
  add_foreign_key "trail_employee_groups", "trails"
  add_foreign_key "trail_employees", "trails"
  add_foreign_key "trail_employees", "users", column: "employee_id"
  add_foreign_key "trails", "users", column: "owner_id"
  add_foreign_key "users", "cargos"
end
