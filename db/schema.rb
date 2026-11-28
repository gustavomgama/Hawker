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

ActiveRecord::Schema[8.1].define(version: 2026_11_28_220100) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "customers", force: :cascade do |t|
    t.string "name", null: false
    t.string "phone"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["phone"], name: "index_customers_on_phone", unique: true, where: "(phone IS NOT NULL)"
  end

  create_table "hawker_profiles", force: :cascade do |t|
    t.string "name"
    t.string "availability", default: "offline", null: false
    t.boolean "broadcasting", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.check_constraint "availability::text = 'online'::text OR availability::text = 'offline'::text", name: "hawker_profiles_availability_check"
    t.check_constraint "broadcasting = false OR availability::text = 'online'::text", name: "hawker_profiles_broadcasting_check"
  end

  create_table "positions", force: :cascade do |t|
    t.decimal "latitude", precision: 9, scale: 6, null: false
    t.decimal "longitude", precision: 9, scale: 6, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_positions_on_created_at"
    t.check_constraint "latitude >= '-90'::integer::numeric AND latitude <= 90::numeric", name: "positions_latitude_range_check"
    t.check_constraint "longitude >= '-180'::integer::numeric AND longitude <= 180::numeric", name: "positions_longitude_range_check"
  end

  create_table "stops", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.text "address", null: false
    t.text "items"
    t.string "status", default: "requested", null: false
    t.integer "sequence"
    t.datetime "accepted_at"
    t.datetime "arrived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "latitude", precision: 9, scale: 6
    t.decimal "longitude", precision: 9, scale: 6
    t.index ["customer_id"], name: "index_stops_on_customer_id"
    t.index ["sequence"], name: "index_stops_on_sequence", unique: true, where: "(((status)::text = 'accepted'::text) OR ((status)::text = 'arrived'::text))"
    t.index ["status", "sequence"], name: "index_stops_on_status_and_sequence"
    t.index ["status"], name: "index_stops_on_status"
    t.check_constraint "(latitude IS NULL) = (longitude IS NULL)", name: "stops_location_pair_check"
    t.check_constraint "latitude IS NULL OR latitude >= '-90'::integer::numeric AND latitude <= 90::numeric", name: "stops_latitude_range_check"
    t.check_constraint "longitude IS NULL OR longitude >= '-180'::integer::numeric AND longitude <= 180::numeric", name: "stops_longitude_range_check"
    t.check_constraint "status::text = 'requested'::text OR status::text = 'accepted'::text OR status::text = 'arrived'::text OR status::text = 'fulfilled'::text OR status::text = 'declined'::text OR status::text = 'expired'::text OR status::text = 'voided'::text OR status::text = 'dropped'::text", name: "stops_status_check"
  end

  add_foreign_key "stops", "customers"
end
