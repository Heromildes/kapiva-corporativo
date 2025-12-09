class TopicSummaryAttempt < ApplicationRecord
  belongs_to :topic_summary
  belongs_to :user

  validates :topic_summary_id, uniqueness: { scope: :user_id, message: "já existe uma tentativa registrada para esta explicação" }
  validates :correct_answers, :total_questions, presence: true
end

