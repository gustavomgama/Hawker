class ValidateRebuiltCheckConstraints < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :hawker_profiles, name: "hawker_profiles_availability_check"
    validate_check_constraint :stops, name: "stops_status_check"
  end
end
