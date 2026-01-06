class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  enum :user_type, { admin: 0, employee: 1 }
  
  belongs_to :cargo, optional: true

  # Relacionamentos com EmployeeGroups (como owner/admin)
  has_many :owned_employee_groups, class_name: 'EmployeeGroup', foreign_key: 'owner_id', dependent: :destroy

  # Relacionamentos com EmployeeGroups (como employee)
  has_many :employee_group_employees, class_name: 'EmployeeGroupEmployee', foreign_key: 'employee_id', dependent: :destroy
  has_many :employee_groups, through: :employee_group_employees, source: :employee_group

  # Relacionamentos com Trails
  has_many :owned_trails, class_name: 'Trail', foreign_key: 'owner_id', dependent: :destroy
  has_many :trail_employees, class_name: 'TrailEmployee', foreign_key: 'employee_id', dependent: :destroy
  has_many :trails, through: :trail_employees, source: :trail
  has_many :trail_dones, dependent: :destroy
  has_many :topic_point_explanations, dependent: :destroy
  has_many :topic_exercise_attempts, dependent: :destroy
  has_many :topic_summary_attempts, dependent: :destroy

  # Métodos auxiliares
  def admin?
    user_type == 'admin'
  end

  def employee?
    user_type == 'employee'
  end

  # Ganha experiência (apenas para employees)
  def add_experience(amount)
    return unless employee?
    increment!(:experience, amount)
  end
end
