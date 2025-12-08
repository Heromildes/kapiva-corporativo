class EmployeeGroupEmployee < ApplicationRecord
  belongs_to :employee_group
  belongs_to :employee, class_name: 'User'
  
  validates :employee_group_id, uniqueness: { scope: :employee_id }
end
