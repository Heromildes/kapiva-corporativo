class TopicAttachment < ApplicationRecord
  belongs_to :trail
  has_one_attached :pdf
  
  # Validação de tamanho máximo: 200 MB
  validate :pdf_size_validation
  validate :pdf_content_type_validation
  
  private
  
  def pdf_size_validation
    return unless pdf.attached?
    
    if pdf.byte_size > 200.megabytes
      errors.add(:pdf, 'deve ter no máximo 200 MB')
    end
  end
  
  def pdf_content_type_validation
    return unless pdf.attached?
    
    unless pdf.content_type == 'application/pdf'
      errors.add(:pdf, 'deve ser um arquivo PDF')
    end
  end
end
