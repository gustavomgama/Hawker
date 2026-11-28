class AddBroadcastingCheckConstraint < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :hawker_profiles, "broadcasting = false OR availability = 'online'", name: "hawker_profiles_broadcasting_check", validate: false
  end
end
