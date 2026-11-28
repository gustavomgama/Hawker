class AddStopLocation < ActiveRecord::Migration[8.1]
  def change
    add_column :stops, :latitude, :decimal, precision: 9, scale: 6
    add_column :stops, :longitude, :decimal, precision: 9, scale: 6

    add_check_constraint :stops, "latitude IS NULL OR latitude BETWEEN -90 AND 90", name: "stops_latitude_range_check", validate: false
    add_check_constraint :stops, "longitude IS NULL OR longitude BETWEEN -180 AND 180", name: "stops_longitude_range_check", validate: false
    add_check_constraint :stops, "(latitude IS NULL) = (longitude IS NULL)", name: "stops_location_pair_check", validate: false
  end
end
