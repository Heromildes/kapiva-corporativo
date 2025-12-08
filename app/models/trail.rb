class Trail < ApplicationRecord
  # Callbacks
  after_initialize :ensure_steps_is_array
  
  # Relationships
  belongs_to :owner, class_name: 'User'
  has_many :trail_employees, dependent: :destroy
  has_many :employees, through: :trail_employees, source: :employee
      has_many :trail_employee_groups, dependent: :destroy
      has_many :employee_groups, through: :trail_employee_groups
      has_many :topic_attachments, dependent: :destroy
      has_many :topic_summaries, dependent: :destroy
      has_many :topic_exercises, dependent: :destroy
  
  # Validations
  validates :title, presence: true, length: { minimum: 3, maximum: 100 }
  validates :description, length: { maximum: 1000 }
  validate :valid_steps_structure
  
  # Scopes
  scope :published, -> { where(published: true) }
  scope :by_owner, ->(owner) { where(owner: owner) }
  scope :recent, -> { order(created_at: :desc) }
  
  # Instance methods
  def published?
    published
  end
  
  private
  
  def ensure_steps_is_array
    self.steps ||= []
  end
  
  def valid_steps_structure
    return if steps.blank?
    
    unless steps.is_a?(Array)
      errors.add(:steps, 'must be an array')
      return
    end
    
    steps.each_with_index do |step, step_index|
      unless step.is_a?(Hash)
        errors.add(:steps, "step at index #{step_index} must be a hash")
        return
      end
      
      required_keys = ['id', 'name', 'color']
      required_keys.each do |key|
        unless step.key?(key)
          errors.add(:steps, "step at index #{step_index} must have '#{key}' key")
        end
      end
      
      unless step['modules'].is_a?(Array)
        errors.add(:steps, "step at index #{step_index} must have 'modules' as an array")
        next
      end
      
      next if step['modules'].empty?
      
      step['modules'].each_with_index do |module_item, module_index|
        unless module_item.is_a?(Hash)
          errors.add(:steps, "module at step #{step_index}, module #{module_index} must be a hash")
          return
        end
        
        unless module_item.key?('title')
          errors.add(:steps, "module at step #{step_index}, module #{module_index} must have 'title' key")
        end
        
        unless module_item['topics'].is_a?(Array)
          errors.add(:steps, "module at step #{step_index}, module #{module_index} must have 'topics' as an array")
          next
        end
        
        module_item['topics'].each_with_index do |topic, topic_index|
          unless topic.is_a?(Hash)
            errors.add(:steps, "topic at step #{step_index}, module #{module_index}, topic #{topic_index} must be a hash")
            return
          end
          
          unless topic.key?('title')
            errors.add(:steps, "topic at step #{step_index}, module #{module_index}, topic #{topic_index} must have 'title' key")
          end
          
          unless topic.key?('category')
            errors.add(:steps, "topic at step #{step_index}, module #{module_index}, topic #{topic_index} must have 'category' key")
          end
        end
      end
    end
  rescue => e
    errors.add(:steps, "não pôde ser validado: #{e.message}")
  end
end
