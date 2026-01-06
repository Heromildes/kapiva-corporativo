class AddCargoToUsers < ActiveRecord::Migration[8.1]
  def change
    add_reference :users, :cargo, null: true, foreign_key: true
  end
end
