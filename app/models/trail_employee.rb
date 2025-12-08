class TrailEmployee < ApplicationRecord
  belongs_to :trail
  belongs_to :employee, class_name: 'User'
  
  validates :trail_id, uniqueness: { scope: :employee_id }
end
