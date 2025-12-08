class EmployeeGroup < ApplicationRecord
  # Callbacks
  before_create :generate_invite_token
  
  # Relacionamento com o admin que criou o grupo
  belongs_to :owner, class_name: 'User'
  
  # Relacionamento many-to-many com funcionários
  has_many :employee_group_employees, dependent: :destroy
  has_many :employees, through: :employee_group_employees, source: :employee
  
  # Relacionamentos com Trails
  has_many :trail_employee_groups, class_name: 'TrailEmployeeGroup', dependent: :destroy
  has_many :trails, through: :trail_employee_groups
  
  # Validações
  validates :name, presence: true, length: { minimum: 2, maximum: 100 }
  validates :description, length: { maximum: 500 }
  validates :owner, presence: true
  validates :invite_token, uniqueness: true, allow_nil: true
  
  # Scopes úteis
  scope :by_owner, ->(owner) { where(owner: owner) }
  scope :recent, -> { order(created_at: :desc) }
  
  # Métodos de instância
  def employee_count
    employees.count
  end
  
  def add_employee(employee)
    return false unless employee.user_type == 'employee'
    return false if employees.include?(employee)
    
    employee_group_employees.create(employee: employee)
  end
  
  def remove_employee(employee)
    relation = employee_group_employees.find_by(employee: employee)
    return false unless relation
    
    relation.destroy
    true
  end
  
  def has_employee?(employee)
    employees.include?(employee)
  end
  
  def invite_url
    Rails.application.routes.url_helpers.accept_employee_group_invite_url(invite_token: invite_token)
  end
  
  private
  
  def generate_invite_token
    loop do
      self.invite_token = SecureRandom.urlsafe_base64(12)
      break unless self.class.exists?(invite_token: invite_token)
    end
  end
end
