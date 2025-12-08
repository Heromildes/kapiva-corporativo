class AddSummariesGeneratedAtToTrails < ActiveRecord::Migration[8.1]
  def change
    add_column :trails, :summaries_generated_at, :datetime
  end
end
