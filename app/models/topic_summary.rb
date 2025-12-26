class TopicSummary < ApplicationRecord
  belongs_to :trail
  belongs_to :owner, class_name: 'User'
  has_many :topic_point_explanations, dependent: :destroy
  has_many :topic_summary_attempts, dependent: :destroy
  has_one_attached :audio # Mantido para compatibilidade
  has_many_attached :audios # Áudios individuais por explicação

  validates :topic_uid, presence: true
  validates :trail_id, uniqueness: { scope: :topic_uid, message: "já existe uma explicação para este tópico nesta trilha" }

  # Scopes
  scope :by_topic, ->(topic_uid) { where(topic_uid: topic_uid) }
  scope :by_trail, ->(trail) { where(trail: trail) }
end
