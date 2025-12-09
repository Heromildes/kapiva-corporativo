class TopicPointExplanation < ApplicationRecord
  belongs_to :topic_summary
  belongs_to :user

  validates :ponto, presence: true
  validates :topic_summary_id, uniqueness: { scope: [:user_id, :ponto], message: "já existe uma explicação para este ponto gerada por este usuário" }
end

