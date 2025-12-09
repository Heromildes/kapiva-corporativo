class CreateTopicSummaryAttempts < ActiveRecord::Migration[8.1]
  def change
    create_table :topic_summary_attempts do |t|
      t.references :topic_summary, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.integer :correct_answers
      t.integer :total_questions
      t.jsonb :user_answers, default: {}

      t.timestamps
    end
    
    add_index :topic_summary_attempts, [:topic_summary_id, :user_id], unique: true, name: 'index_topic_summary_attempts_unique'
  end
end
