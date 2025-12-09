class TopicExerciseAttempt < ApplicationRecord
  belongs_to :topic_exercise
  belongs_to :user

  validates :topic_exercise_id, uniqueness: { scope: :user_id, message: "já existe uma tentativa registrada para este exercício" }
  validates :score, :correct_answers, :wrong_answers, :total_questions, presence: true
end

