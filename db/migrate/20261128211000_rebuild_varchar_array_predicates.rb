class RebuildVarcharArrayPredicates < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    remove_check_constraint :hawker_profiles, name: "hawker_profiles_availability_check"
    add_check_constraint :hawker_profiles, "availability = 'online' OR availability = 'offline'", name: "hawker_profiles_availability_check", validate: false

    remove_check_constraint :stops, name: "stops_status_check"
    add_check_constraint :stops, "status = 'requested' OR status = 'accepted' OR status = 'arrived' OR status = 'fulfilled' OR status = 'declined' OR status = 'expired' OR status = 'voided' OR status = 'dropped'", name: "stops_status_check", validate: false

    remove_index :stops, name: "index_stops_on_sequence", algorithm: :concurrently
    add_index :stops, :sequence, name: "index_stops_on_sequence", unique: true, where: "status = 'accepted' OR status = 'arrived'", algorithm: :concurrently
  end

  def down
    remove_index :stops, name: "index_stops_on_sequence", algorithm: :concurrently
    add_index :stops, :sequence, name: "index_stops_on_sequence", unique: true, where: "status IN ('accepted', 'arrived')", algorithm: :concurrently

    remove_check_constraint :stops, name: "stops_status_check"
    add_check_constraint :stops, "status IN ('requested', 'accepted', 'arrived', 'fulfilled', 'declined', 'expired', 'voided', 'dropped')", name: "stops_status_check", validate: false

    remove_check_constraint :hawker_profiles, name: "hawker_profiles_availability_check"
    add_check_constraint :hawker_profiles, "availability IN ('online', 'offline')", name: "hawker_profiles_availability_check", validate: false
  end
end
