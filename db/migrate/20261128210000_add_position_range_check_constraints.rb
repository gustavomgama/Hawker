class AddPositionRangeCheckConstraints < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :positions, "latitude BETWEEN -90 AND 90", name: "positions_latitude_range_check", validate: false
    add_check_constraint :positions, "longitude BETWEEN -180 AND 180", name: "positions_longitude_range_check", validate: false
  end
end
