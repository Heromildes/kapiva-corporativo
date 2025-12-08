class CreateTrailEmployees < ActiveRecord::Migration[8.1]
  def change
    create_table :trail_employees do |t|
      t.references :trail, null: false, foreign_key: true
      t.references :employee, null: false, foreign_key: { to_table: :users }

      t.timestamps
    end
    add_index :trail_employees, [:trail_id, :employee_id], unique: true
  end
end
