class AddStateCheckConstraints < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :hawker_profiles, "availability IN ('online', 'offline')", name: "hawker_profiles_availability_check", validate: false
    add_check_constraint :stops, "status IN ('requested', 'accepted', 'arrived', 'fulfilled', 'declined', 'expired', 'voided', 'dropped')", name: "stops_status_check", validate: false
  end
end
