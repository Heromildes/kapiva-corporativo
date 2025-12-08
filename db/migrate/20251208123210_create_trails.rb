class CreateTrails < ActiveRecord::Migration[8.1]
  def change
    create_table :trails do |t|
      t.string :title, null: false
      t.text :description
      t.jsonb :steps, null: false, default: '[]'
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.boolean :published, default: false

      t.timestamps
    end
    
    add_index :trails, :published
  end
end
