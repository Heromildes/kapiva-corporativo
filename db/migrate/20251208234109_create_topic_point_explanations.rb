class CreateTopicPointExplanations < ActiveRecord::Migration[8.1]
  def change
    create_table :topic_point_explanations do |t|
      t.references :topic_summary, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :ponto, null: false
      t.jsonb :explicacao, default: {}

      t.timestamps
    end
    
    add_index :topic_point_explanations, [:topic_summary_id, :user_id, :ponto], unique: true, name: 'index_topic_point_explanations_unique'
  end
end
