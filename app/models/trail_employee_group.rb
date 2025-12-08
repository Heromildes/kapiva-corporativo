class TrailEmployeeGroup < ApplicationRecord
  belongs_to :trail
  belongs_to :employee_group
  
  validates :trail_id, uniqueness: { scope: :employee_group_id }
end
