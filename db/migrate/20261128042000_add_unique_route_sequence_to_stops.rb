class AddUniqueRouteSequenceToStops < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :stops, :sequence, unique: true, where: "status IN ('accepted', 'arrived')", algorithm: :concurrently
  end
end
