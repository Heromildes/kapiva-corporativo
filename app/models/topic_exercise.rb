class TopicExercise < ApplicationRecord
  belongs_to :trail
  belongs_to :owner, class_name: 'User'
  has_many :topic_exercise_attempts, dependent: :destroy

  validates :topic_uid, presence: true
  validates :trail_id, uniqueness: { scope: :topic_uid, message: "já existe um exercício para este tópico nesta trilha" }

  # Scopes
  scope :by_topic, ->(topic_uid) { where(topic_uid: topic_uid) }
  scope :by_trail, ->(trail) { where(trail: trail) }
end
