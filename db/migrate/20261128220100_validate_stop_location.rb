class ValidateStopLocation < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :stops, name: "stops_latitude_range_check"
    validate_check_constraint :stops, name: "stops_longitude_range_check"
    validate_check_constraint :stops, name: "stops_location_pair_check"
  end
end
