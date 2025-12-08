class CreateTrailEmployeeGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :trail_employee_groups do |t|
      t.references :trail, null: false, foreign_key: true
      t.references :employee_group, null: false, foreign_key: true

      t.timestamps
    end
    add_index :trail_employee_groups, [:trail_id, :employee_group_id], unique: true
  end
end
