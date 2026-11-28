class PrunePositionsJob < ApplicationJob
  def perform(cutoff)
    Position.where(created_at: ..cutoff).delete_all
  end
end
