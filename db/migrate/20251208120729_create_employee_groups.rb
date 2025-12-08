class CreateEmployeeGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :employee_groups do |t|
      t.string :name
      t.text :description
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.string :invite_token

      t.timestamps
    end
    add_index :employee_groups, :invite_token, unique: true
  end
end
