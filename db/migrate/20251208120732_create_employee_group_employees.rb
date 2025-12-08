class CreateEmployeeGroupEmployees < ActiveRecord::Migration[8.1]
  def change
    create_table :employee_group_employees do |t|
      t.references :employee_group, null: false, foreign_key: true
      t.references :employee, null: false, foreign_key: { to_table: :users }

      t.timestamps
    end
    add_index :employee_group_employees, [:employee_group_id, :employee_id], unique: true
  end
end
