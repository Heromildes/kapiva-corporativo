class AddExperienceToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :experience, :integer, default: 0, null: false
  end
end
