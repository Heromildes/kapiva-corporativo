class Cargo < ApplicationRecord
  has_many :employees, class_name: 'User', foreign_key: 'cargo_id', dependent: :nullify
  
  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :color, presence: true, inclusion: { in: %w[success warning error primary secondary] }
  
  # Converte o nome da cor para hex
  def color_hex
    case color
    when 'success'
      '#22c55e'
    when 'warning'
      '#f59e0b'
    when 'error'
      '#ef4444'
    when 'primary'
      '#3b82f6'
    when 'secondary'
      '#f000b9'
    else
      '#22c55e' # default success
    end
  end
  
  # Retorna a cor de fundo com opacidade
  def color_bg_rgba
    hex = color_hex.gsub('#', '')
    r = hex[0..1].to_i(16)
    g = hex[2..3].to_i(16)
    b = hex[4..5].to_i(16)
    "rgba(#{r}, #{g}, #{b}, 0.1)"
  end
end
