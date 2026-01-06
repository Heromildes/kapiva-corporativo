class Cargo < ApplicationRecord
  has_many :employees, class_name: 'User', foreign_key: 'cargo_id', dependent: :nullify
  
  validates :name, presence: true, uniqueness: { case_sensitive: false }
end
