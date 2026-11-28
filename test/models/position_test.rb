require "test_helper"

class PositionTest < ActiveSupport::TestCase
  test "the database refuses a coordinate outside the range the model allows" do
    position = Position.create!(latitude: -23.55052, longitude: -46.633308)

    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { position.update_columns(latitude: 91) }
    end

    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { position.update_columns(longitude: 181) }
    end

    assert_equal(-23.55052, position.reload.latitude.to_f)
  end
end
