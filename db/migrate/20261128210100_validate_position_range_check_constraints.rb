class ValidatePositionRangeCheckConstraints < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :positions, name: "positions_latitude_range_check"
    validate_check_constraint :positions, name: "positions_longitude_range_check"
  end
end
