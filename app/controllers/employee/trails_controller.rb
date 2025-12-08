require 'set'

module Employee
  class TrailsController < ApplicationController
    before_action :authenticate_user!
    before_action :ensure_employee
    before_action :set_trail, only: [:show, :show_summary, :show_exercise]

    def index
      # Buscar trilhas compartilhadas diretamente com o employee
      direct_trails = current_user.trails.includes(:owner, :topic_summaries, :topic_exercises)
      
      # Buscar trilhas compartilhadas através dos grupos que o employee pertence
      employee_group_ids = current_user.employee_groups.pluck(:id)
      group_trails = Trail.joins(:trail_employee_groups)
                          .where(trail_employee_groups: { employee_group_id: employee_group_ids })
                          .includes(:owner, :topic_summaries, :topic_exercises)
      
      # Combinar e remover duplicatas
      @trails = (direct_trails + group_trails).uniq.sort_by(&:created_at).reverse
    end

    def show
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        redirect_to employee_trails_path, alert: 'Você não tem acesso a esta trilha.'
        return
      end
      
      # Carregar dados necessários para a view (similar ao admin)
      # Extrair topic IDs dos steps
      topic_ids = []
      (@trail.steps || []).each do |step|
        (step['modules'] || []).each do |module_item|
          (module_item['topics'] || []).each do |topic|
            topic_ids << (topic[:id] || topic['id']).to_s
          end
        end
      end
      
      @completed_topics = Set.new(current_user.trail_dones.where(code: topic_ids).pluck(:code))
      
      # Mapear summaries e exercises por topic_uid
      @generated_summaries = {}
      @trail.topic_summaries.each do |summary|
        @generated_summaries[summary.topic_uid] = summary
      end
      
      @generated_exercises = {}
      @trail.topic_exercises.each do |exercise|
        @generated_exercises[exercise.topic_uid] = exercise
      end
      
      # Carregar attachments
      @topic_attachments = {}
      @trail.topic_attachments.each do |attachment|
        @topic_attachments[attachment.topic_uid] = attachment
      end
    end

    def show_summary
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        redirect_to employee_trails_path, alert: 'Você não tem acesso a esta trilha.'
        return
      end
      
      topic_uid = params[:topic_uid]
      @topic_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      
      unless @topic_summary
        redirect_to employee_trail_path(@trail), alert: 'Explicação não encontrada.'
        return
      end
    end

    def show_exercise
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        redirect_to employee_trails_path, alert: 'Você não tem acesso a esta trilha.'
        return
      end
      
      topic_uid = params[:topic_uid]
      @topic_exercise = @trail.topic_exercises.find_by(topic_uid: topic_uid)
      
      unless @topic_exercise
        redirect_to employee_trail_path(@trail), alert: 'Exercícios não encontrados.'
        return
      end
    end

    private

    def ensure_employee
      unless current_user&.employee?
        redirect_to root_path, alert: 'Acesso negado.'
      end
    end

    def set_trail
      @trail = Trail.find_by(id: params[:id])
      unless @trail
        redirect_to employee_trails_path, alert: 'Trilha não encontrada.'
      end
    end

    def has_access_to_trail?(trail)
      # Verificar se tem acesso direto
      return true if current_user.trails.include?(trail)
      
      # Verificar se tem acesso através de grupos
      employee_group_ids = current_user.employee_groups.pluck(:id)
      trail.employee_groups.where(id: employee_group_ids).exists?
    end
  end
end

