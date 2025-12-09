class CreateTopicExerciseAttempts < ActiveRecord::Migration[8.1]
  def change
    create_table :topic_exercise_attempts do |t|
      t.references :topic_exercise, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.integer :score
      t.integer :correct_answers
      t.integer :wrong_answers
      t.integer :total_questions
      t.jsonb :user_answers, default: {}

      t.timestamps
    end
    
    add_index :topic_exercise_attempts, [:topic_exercise_id, :user_id], unique: true, name: 'index_topic_exercise_attempts_unique'
  end
end
