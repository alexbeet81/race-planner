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

ActiveRecord::Schema[8.1].define(version: 2026_12_23_130000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "driver_availabilities", force: :cascade do |t|
    t.integer "status"
    t.bigint "driver_id", null: false
    t.bigint "race_id", null: false
    t.datetime "window_start_at"
    t.datetime "window_end_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["driver_id"], name: "index_driver_availabilities_on_driver_id"
    t.index ["race_id"], name: "index_driver_availabilities_on_race_id"
  end

  create_table "drivers", force: :cascade do |t|
    t.string "name"
    t.bigint "race_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "time_zone", default: "Europe/London", null: false
    t.string "colour", null: false
    t.integer "max_stints_in_a_row"
    t.string "token", null: false
    t.index ["race_id"], name: "index_drivers_on_race_id"
    t.index ["token"], name: "index_drivers_on_token", unique: true
  end

  create_table "edit_locks", force: :cascade do |t|
    t.bigint "race_id", null: false
    t.string "holder", null: false
    t.datetime "active_at", null: false
    t.index ["race_id"], name: "index_edit_locks_on_race_id", unique: true
  end

  create_table "races", force: :cascade do |t|
    t.string "name"
    t.interval "race_duration"
    t.datetime "session_start"
    t.decimal "fuel_tank"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "token", null: false
    t.datetime "green_flag_at"
    t.time "green_flag_time_of_day"
    t.decimal "fuel_per_lap"
    t.decimal "fuel_save_fuel_per_lap"
    t.decimal "fuel_save_factor", default: "1.006", null: false
    t.interval "pit_stop_time"
    t.interval "tyre_change_time"
    t.string "password"
    t.index ["token"], name: "index_races_on_token", unique: true
  end

  create_table "reference_laps", force: :cascade do |t|
    t.bigint "driver_id", null: false
    t.bigint "time_of_day_period_id", null: false
    t.string "fuel_mode", null: false
    t.decimal "lap_time", precision: 7, scale: 3, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "starting_guess", default: false, null: false
    t.index ["driver_id", "time_of_day_period_id", "fuel_mode"], name: "index_reference_laps_one_per_cell", unique: true
    t.index ["driver_id"], name: "index_reference_laps_on_driver_id"
    t.index ["time_of_day_period_id"], name: "index_reference_laps_on_time_of_day_period_id"
  end

  create_table "stints", force: :cascade do |t|
    t.integer "number", null: false
    t.bigint "driver_id"
    t.bigint "race_id", null: false
    t.integer "actual_laps"
    t.integer "actual_in_lap"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "fuel_mode", default: "standard", null: false
    t.boolean "change_tyres", default: false, null: false
    t.decimal "pace_adjustment", precision: 6, scale: 3
    t.datetime "actual_end_at"
    t.index ["driver_id"], name: "index_stints_on_driver_id"
    t.index ["race_id", "number"], name: "index_stints_on_race_id_and_number", unique: true
    t.index ["race_id"], name: "index_stints_on_race_id"
  end

  create_table "time_of_day_periods", force: :cascade do |t|
    t.bigint "race_id", null: false
    t.string "name", null: false
    t.time "start_time_of_day", null: false
    t.decimal "factor", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "token", null: false
    t.index ["race_id", "start_time_of_day"], name: "index_time_of_day_periods_on_race_id_and_start_time_of_day", unique: true
    t.index ["race_id"], name: "index_time_of_day_periods_on_race_id"
    t.index ["token"], name: "index_time_of_day_periods_on_token", unique: true
  end

  add_foreign_key "driver_availabilities", "drivers"
  add_foreign_key "driver_availabilities", "races"
  add_foreign_key "drivers", "races"
  add_foreign_key "edit_locks", "races"
  add_foreign_key "reference_laps", "drivers"
  add_foreign_key "reference_laps", "time_of_day_periods"
  add_foreign_key "stints", "drivers"
  add_foreign_key "stints", "races"
  add_foreign_key "time_of_day_periods", "races"
end
