# frozen_string_literal: true

module Api
  module V1
    class TrailsController < BaseController
      def index
        # Buscar trilhas compartilhadas diretamente com o employee
        direct_trails = current_user.trails.includes(:owner, :topic_summaries, :topic_exercises)
        
        # Buscar trilhas compartilhadas através dos grupos que o employee pertence
        employee_group_ids = current_user.employee_groups.pluck(:id)
        group_trails = Trail.joins(:trail_employee_groups)
                            .where(trail_employee_groups: { employee_group_id: employee_group_ids })
                            .includes(:owner, :topic_summaries, :topic_exercises)
        
        # Combinar e remover duplicatas
        trails = (direct_trails + group_trails).uniq.sort_by(&:created_at).reverse
        
        # Calcular progresso de nível
        level_data = compute_level_progress(current_user)
        
        render json: {
          trails: trails.map do |trail|
            # Calcular progresso da trilha
            topic_ids = []
            (trail.steps || []).each do |step|
              (step['modules'] || []).each do |module_item|
                (module_item['topics'] || []).each do |topic|
                  topic_ids << (topic[:id] || topic['id']).to_s
                end
              end
            end
            
            completed_topics = current_user.trail_dones.where(code: topic_ids).count
            total_topics = topic_ids.count
            progress_percentage = total_topics > 0 ? ((completed_topics.to_f / total_topics) * 100).round(1) : 0
            
            {
              id: trail.id,
              title: trail.title,
              description: trail.description,
              steps_count: trail.steps&.count || 0,
              created_at: trail.created_at,
              owner_name: trail.owner&.name,
              completed_topics: completed_topics,
              total_topics: total_topics,
              progress_percentage: progress_percentage
            }
          end,
          user: {
            name: current_user.name,
            level: level_data[:current_level],
            xp_into_level: level_data[:xp_into_level],
            xp_to_next_level: level_data[:xp_to_next_level],
            level_progress: level_data[:level_progress],
            experience: current_user.experience
          }
        }, status: :ok
      end
      
      def show
        trail = Trail.find_by(id: params[:id])
        
        unless trail
          render json: { error: 'Trilha não encontrada' }, status: :not_found
          return
        end
        
        # Verificar se o employee tem acesso a esta trilha
        has_access = current_user.trails.include?(trail) || 
                     trail.employee_groups.where(id: current_user.employee_groups.pluck(:id)).exists?
        
        unless has_access
          render json: { error: 'Você não tem acesso a esta trilha' }, status: :forbidden
          return
        end
        
        # Extrair topic IDs dos steps
        topic_ids = []
        (trail.steps || []).each do |step|
          (step['modules'] || []).each do |module_item|
            (module_item['topics'] || []).each do |topic|
              topic_ids << (topic[:id] || topic['id']).to_s
            end
          end
        end
        
        completed_topics = current_user.trail_dones.where(code: topic_ids).pluck(:code).to_set
        total_topics = topic_ids.count
        progress_percentage = total_topics > 0 ? ((completed_topics.size.to_f / total_topics) * 100).round(1) : 0
        
        # Mapear summaries e exercises por topic_uid
        generated_summaries = {}
        trail.topic_summaries.each do |summary|
          generated_summaries[summary.topic_uid] = true
        end
        
        generated_exercises = {}
        trail.topic_exercises.each do |exercise|
          generated_exercises[exercise.topic_uid] = true
        end
        
        # Carregar pontos ganhos por tópico
        topic_points = {}
        completed_topics.each do |topic_uid|
          exercise = trail.topic_exercises.find_by(topic_uid: topic_uid)
          if exercise
            attempt = exercise.topic_exercise_attempts.find_by(user: current_user)
            if attempt
              topic_points[topic_uid] = attempt.correct_answers * 10
              next
            end
          end
          
          summary = trail.topic_summaries.find_by(topic_uid: topic_uid)
          if summary
            attempt = summary.topic_summary_attempts.find_by(user: current_user)
            if attempt
              topic_points[topic_uid] = attempt.correct_answers * 10
            end
          end
        end
        
        render json: {
          trail: {
            id: trail.id,
            title: trail.title,
            description: trail.description,
            steps: trail.steps || [],
            created_at: trail.created_at,
            owner_name: trail.owner&.name
          },
          progress: {
            completed_topics: completed_topics.to_a,
            total_topics: total_topics,
            progress_percentage: progress_percentage
          },
          generated_summaries: generated_summaries,
          generated_exercises: generated_exercises,
          topic_points: topic_points
        }, status: :ok
      end
      
      def summary
        trail = Trail.find_by(id: params[:id])
        
        unless trail
          render json: { error: 'Trilha não encontrada' }, status: :not_found
          return
        end
        
        # Verificar acesso
        has_access = current_user.trails.include?(trail) || 
                     trail.employee_groups.where(id: current_user.employee_groups.pluck(:id)).exists?
        
        unless has_access
          render json: { error: 'Você não tem acesso a esta trilha' }, status: :forbidden
          return
        end
        
        topic_uid = params[:topic_uid]
        topic_summary = trail.topic_summaries.find_by(topic_uid: topic_uid)
        
        unless topic_summary
          render json: { error: 'Explicação não encontrada' }, status: :not_found
          return
        end
        
        # Carregar explicações de pontos já geradas
        point_explanations = {}
        topic_summary.topic_point_explanations.where(user: current_user).each do |explanation|
          point_explanations[explanation.ponto] = explanation.explicacao
        end
        
        # Verificar se já existe tentativa
        existing_attempt = topic_summary.topic_summary_attempts.find_by(user: current_user)
        
        # Parse result
        result = topic_summary.result
        result = JSON.parse(result) if result.is_a?(String)
        
        render json: {
          topic_summary: {
            id: topic_summary.id,
            subject: topic_summary.subject,
            content: topic_summary.content,
            topic_uid: topic_summary.topic_uid,
            result: result
          },
          point_explanations: point_explanations,
          has_existing_attempt: existing_attempt.present?
        }, status: :ok
      end
      
      def audio_summary
        trail = Trail.find_by(id: params[:id])
        
        unless trail
          render json: { error: 'Trilha não encontrada' }, status: :not_found
          return
        end
        
        # Verificar acesso
        has_access = current_user.trails.include?(trail) || 
                     trail.employee_groups.where(id: current_user.employee_groups.pluck(:id)).exists?
        
        unless has_access
          render json: { error: 'Você não tem acesso a esta trilha' }, status: :forbidden
          return
        end
        
        topic_uid = params[:topic_uid]
        topic_summary = trail.topic_summaries.find_by(topic_uid: topic_uid)
        
        unless topic_summary
          render json: { error: 'Explicação não encontrada' }, status: :not_found
          return
        end
        
        # Verificar se os áudios existem
        unless topic_summary.audios.attached?
          render json: { 
            generating: true,
            topic_summary: {
              id: topic_summary.id,
              subject: topic_summary.subject,
              content: topic_summary.content,
              topic_uid: topic_summary.topic_uid
            }
          }, status: :ok
          return
        end
        
        # Parse result
        result = topic_summary.result
        result = JSON.parse(result) if result.is_a?(String)
        
        # Buscar URLs dos áudios
        audio_urls = []
        topic_summary.audios.each do |audio|
          audio_urls << rails_blob_url(audio, only_path: false)
        end
        
        render json: {
          topic_summary: {
            id: topic_summary.id,
            subject: topic_summary.subject,
            content: topic_summary.content,
            topic_uid: topic_summary.topic_uid,
            result: result
          },
          audio_urls: audio_urls,
          generating: false
        }, status: :ok
      end
      
      def generate_point_explanation
        trail = Trail.find_by(id: params[:id])
        
        unless trail
          render json: { success: false, error: 'Trilha não encontrada' }, status: :not_found
          return
        end
        
        # Verificar acesso
        has_access = current_user.trails.include?(trail) || 
                     trail.employee_groups.where(id: current_user.employee_groups.pluck(:id)).exists?
        
        unless has_access
          render json: { success: false, error: 'Acesso negado' }, status: :forbidden
          return
        end
        
        topic_uid = params[:topic_uid]
        ponto = params[:ponto]
        contexto = params[:contexto] || ''
        
        topic_summary = trail.topic_summaries.find_by(topic_uid: topic_uid)
        unless topic_summary
          render json: { success: false, error: 'Explicação não encontrada' }, status: :not_found
          return
        end
        
        # Verificar se já existe explicação gerada
        existing_explanation = topic_summary.topic_point_explanations.find_by(user: current_user, ponto: ponto)
        if existing_explanation
          render json: { 
            success: true, 
            explicacao: existing_explanation.explicacao
          }
          return
        end
        
        # Gerar explicação sobre o ponto específico
        service = GenerateTopicSummary.new(
          subject: topic_summary.subject,
          content: "#{topic_summary.content} - #{ponto}",
          size: 'curto',
          observations: "Explique detalhadamente sobre: #{ponto}. Contexto: #{contexto}",
          timeout: 90
        )
        
        result = service.call
        
        if result[:success] && result[:result]['conteudo']&.first
          explicacao = result[:result]['conteudo'].find { |item| item['tipo'] == 'explicacao' }
          if explicacao
            point_explanation = topic_summary.topic_point_explanations.create!(
              user: current_user,
              ponto: ponto,
              explicacao: {
                titulo: explicacao['titulo'] || ponto,
                texto: explicacao['texto'],
                pontos: explicacao['pontos'] || []
              }
            )
            
            render json: { 
              success: true, 
              explicacao: point_explanation.explicacao
            }
          else
            render json: { success: false, error: 'Não foi possível gerar a explicação' }
          end
        else
          render json: { success: false, error: result[:error] || 'Erro ao gerar explicação' }
        end
      end
      
      def save_summary_result
        trail = Trail.find_by(id: params[:id])
        
        unless trail
          render json: { success: false, error: 'Trilha não encontrada' }, status: :not_found
          return
        end
        
        # Verificar acesso
        has_access = current_user.trails.include?(trail) || 
                     trail.employee_groups.where(id: current_user.employee_groups.pluck(:id)).exists?
        
        unless has_access
          render json: { success: false, error: 'Acesso negado' }, status: :forbidden
          return
        end
        
        topic_uid = params[:topic_uid]
        topic_summary = trail.topic_summaries.find_by(topic_uid: topic_uid)
        
        unless topic_summary
          render json: { success: false, error: 'Explicação não encontrada' }, status: :not_found
          return
        end
        
        # Verificar se já existe tentativa
        existing_attempt = topic_summary.topic_summary_attempts.find_by(user: current_user)
        if existing_attempt
          render json: { success: false, error: 'Tentativa já registrada' }, status: :unprocessable_entity
          return
        end
        
        correct_answers = params[:correct_answers].to_i
        total_questions = params[:total_questions].to_i
        
        attempt = topic_summary.topic_summary_attempts.create!(
          user: current_user,
          correct_answers: correct_answers,
          total_questions: total_questions
        )
        
        # Calcular XP ganho
        xp_gained = correct_answers * 10
        current_user.increment!(:experience, xp_gained)
        
        # Marcar tópico como concluído
        TrailDone.find_or_create_by(user: current_user, code: topic_uid)
        
        render json: { success: true, attempt: attempt, xp_gained: xp_gained }
      rescue ActiveRecord::RecordInvalid => e
        render json: { success: false, error: e.message }, status: :unprocessable_entity
      rescue => e
        Rails.logger.error "[Api::V1::TrailsController#save_summary_result] Erro: #{e.message}"
        render json: { success: false, error: 'Erro ao salvar resultado' }, status: :internal_server_error
      end
      
      def exercise
        trail = Trail.find_by(id: params[:id])
        
        unless trail
          render json: { error: 'Trilha não encontrada' }, status: :not_found
          return
        end
        
        # Verificar acesso
        has_access = current_user.trails.include?(trail) || 
                     trail.employee_groups.where(id: current_user.employee_groups.pluck(:id)).exists?
        
        unless has_access
          render json: { error: 'Você não tem acesso a esta trilha' }, status: :forbidden
          return
        end
        
        topic_uid = params[:topic_uid]
        topic_exercise = trail.topic_exercises.find_by(topic_uid: topic_uid)
        
        unless topic_exercise
          render json: { error: 'Exercícios não encontrados' }, status: :not_found
          return
        end
        
        # Verificar se já existe tentativa
        existing_attempt = topic_exercise.topic_exercise_attempts.find_by(user: current_user)
        
        # Parse result
        result = topic_exercise.result
        result = JSON.parse(result) if result.is_a?(String)
        
        render json: {
          topic_exercise: {
            id: topic_exercise.id,
            subject: topic_exercise.subject,
            content: topic_exercise.content,
            topic_uid: topic_exercise.topic_uid,
            result: result
          },
          has_existing_attempt: existing_attempt.present?
        }, status: :ok
      end
      
      def save_exercise_result
        trail = Trail.find_by(id: params[:id])
        
        unless trail
          render json: { success: false, error: 'Trilha não encontrada' }, status: :not_found
          return
        end
        
        # Verificar acesso
        has_access = current_user.trails.include?(trail) || 
                     trail.employee_groups.where(id: current_user.employee_groups.pluck(:id)).exists?
        
        unless has_access
          render json: { success: false, error: 'Acesso negado' }, status: :forbidden
          return
        end
        
        topic_uid = params[:topic_uid]
        topic_exercise = trail.topic_exercises.find_by(topic_uid: topic_uid)
        
        unless topic_exercise
          render json: { success: false, error: 'Exercício não encontrado' }, status: :not_found
          return
        end
        
        # Verificar se já existe tentativa
        existing_attempt = topic_exercise.topic_exercise_attempts.find_by(user: current_user)
        if existing_attempt
          render json: { success: false, error: 'Tentativa já registrada' }, status: :unprocessable_entity
          return
        end
        
        correct_answers = params[:correct_answers].to_i
        total_questions = params[:total_questions].to_i
        
        attempt = topic_exercise.topic_exercise_attempts.create!(
          user: current_user,
          score: ((correct_answers.to_f / total_questions) * 100).round,
          correct_answers: correct_answers,
          wrong_answers: total_questions - correct_answers,
          total_questions: total_questions,
          user_answers: {}
        )
        
        # Calcular XP ganho
        xp_gained = correct_answers * 10
        current_user.increment!(:experience, xp_gained)
        
        # Marcar tópico como concluído
        TrailDone.find_or_create_by(user: current_user, code: topic_uid)
        
        render json: { success: true, attempt: attempt, xp_gained: xp_gained }
      rescue ActiveRecord::RecordInvalid => e
        render json: { success: false, error: e.message }, status: :unprocessable_entity
      rescue => e
        Rails.logger.error "[Api::V1::TrailsController#save_exercise_result] Erro: #{e.message}"
        render json: { success: false, error: 'Erro ao salvar resultado' }, status: :internal_server_error
      end
      
      private
      
      def compute_level_progress(user)
        xp = user.experience || 0

        # Função que retorna o XP total necessário para atingir o level x
        def xp_for_level(x)
          (50.0 / 3) * (x**3 - 6*x**2 + 17*x - 12)
        end

        # Descobre qual é o level atual
        level = 1
        while xp >= xp_for_level(level + 1)
          level += 1
        end

        xp_current_level = xp_for_level(level).to_i
        xp_next_level = xp_for_level(level + 1).to_i
        xp_into_level = xp - xp_current_level
        xp_to_next_level = xp_next_level - xp_current_level
        level_progress = xp_to_next_level > 0 ? ((xp_into_level.to_f / xp_to_next_level) * 100).round : 0
        
        {
          current_level: level,
          xp_into_level: xp_into_level,
          xp_to_next_level: xp_to_next_level,
          level_progress: level_progress
        }
      end
    end
  end
end

