class CreateTopicSummaries < ActiveRecord::Migration[8.1]
  def change
    create_table :topic_summaries do |t|
      t.references :trail, null: false, foreign_key: true
      t.string :topic_uid, null: false
      t.string :subject
      t.string :content
      t.string :size
      t.text :observations
      t.jsonb :result, default: {}
      t.references :owner, null: false, foreign_key: { to_table: :users }

      t.timestamps
    end
    
    add_index :topic_summaries, [:trail_id, :topic_uid], unique: true
  end
end
