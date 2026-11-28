class ValidateBroadcastingCheckConstraint < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :hawker_profiles, name: "hawker_profiles_broadcasting_check"
  end
end
