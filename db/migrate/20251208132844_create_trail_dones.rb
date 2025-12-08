class CreateTrailDones < ActiveRecord::Migration[8.1]
  def change
    create_table :trail_dones do |t|
      t.string :code
      t.references :user, null: false, foreign_key: true

      t.timestamps
    end
  end
end
