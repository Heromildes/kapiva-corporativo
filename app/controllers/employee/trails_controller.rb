require 'set'

module Employee
  class TrailsController < ApplicationController
    before_action :authenticate_user!
    before_action :ensure_employee
    before_action :set_trail, only: [:show, :show_summary, :show_audio_summary, :generate_audio, :check_audio_status, :show_exercise, :generate_point_explanation, :save_exercise_result, :save_summary_result, :trail_ranking]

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
      
      # Calcular progresso de nível
      compute_level_progress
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
      
      # Calcular progresso geral
      @total_topics = topic_ids.count
      @completed_topics_count = @completed_topics.size
      @progress_percentage = @total_topics > 0 ? ((@completed_topics_count.to_f / @total_topics) * 100).round : 0
      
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

      # Carregar pontos ganhos por tópico (apenas para tópicos concluídos)
      @topic_points = {}
      @completed_topics.each do |topic_uid|
        # Buscar pontos de exercício
        exercise = @generated_exercises[topic_uid]
        if exercise
          attempt = exercise.topic_exercise_attempts.find_by(user: current_user)
          if attempt
            @topic_points[topic_uid] = attempt.correct_answers * 10
            next
          end
        end

        # Buscar pontos de explicação
        summary = @generated_summaries[topic_uid]
        if summary
          attempt = summary.topic_summary_attempts.find_by(user: current_user)
          if attempt
            @topic_points[topic_uid] = attempt.correct_answers * 10
          end
        end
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

      # Carregar explicações de pontos já geradas por este employee
      @point_explanations = {}
      @topic_summary.topic_point_explanations.where(user: current_user).each do |explanation|
        @point_explanations[explanation.ponto] = explanation.explicacao
      end

      # Verificar se já existe uma tentativa (primeira tentativa já foi salva)
      @existing_attempt = @topic_summary.topic_summary_attempts.find_by(user: current_user)
    end

    def show_audio_summary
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

      # Se os áudios não existem, mostra página de loading
      unless @topic_summary.audios.attached?
        @generating = true
        return
      end
    end

    def generate_audio
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        render json: { success: false, error: 'Acesso negado.' }, status: :forbidden
        return
      end
      
      topic_uid = params[:topic_uid]
      @topic_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      
      unless @topic_summary
        render json: { success: false, error: 'Explicação não encontrada.' }, status: :not_found
        return
      end

      # Conta quantas explicações existem
      explanation_count = 0
      if @topic_summary.result.present?
        content = @topic_summary.result.is_a?(String) ? JSON.parse(@topic_summary.result) : @topic_summary.result
        if content['conteudo'] && content['conteudo'].is_a?(Array)
          explanation_count = content['conteudo'].count { |item| item['tipo'] == 'explicacao' }
        end
      end

      # Verifica se todos os áudios já foram gerados
      audio_count = @topic_summary.audios.attached? ? @topic_summary.audios.count : 0
      if explanation_count > 0 && audio_count >= explanation_count
        render json: { success: true, audio_ready: true, url: show_audio_summary_employee_trail_path(@trail, topic_uid: topic_uid) }
        return
      end

      # Gera o áudio
      service = GenerateTopicAudio.new(topic_summary: @topic_summary)
      result = service.call

      if result[:success]
        render json: { success: true, audio_ready: true, url: show_audio_summary_employee_trail_path(@trail, topic_uid: topic_uid) }
      else
        render json: { success: false, error: result[:error] }, status: :unprocessable_entity
      end
    end

    def check_audio_status
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        render json: { success: false, error: 'Acesso negado.' }, status: :forbidden
        return
      end
      
      topic_uid = params[:topic_uid]
      @topic_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      
      unless @topic_summary
        render json: { success: false, error: 'Explicação não encontrada.' }, status: :not_found
        return
      end

      # Conta quantas explicações existem
      explanation_count = 0
      if @topic_summary.result.present?
        content = @topic_summary.result.is_a?(String) ? JSON.parse(@topic_summary.result) : @topic_summary.result
        if content['conteudo'] && content['conteudo'].is_a?(Array)
          explanation_count = content['conteudo'].count { |item| item['tipo'] == 'explicacao' }
        end
      end

      # Verifica se todos os áudios foram gerados
      audio_count = @topic_summary.audios.attached? ? @topic_summary.audios.count : 0
      all_audios_ready = explanation_count > 0 && audio_count >= explanation_count

      if all_audios_ready
        render json: { success: true, audio_ready: true, url: show_audio_summary_employee_trail_path(@trail, topic_uid: topic_uid) }
      else
        render json: { success: true, audio_ready: false, progress: "#{audio_count}/#{explanation_count}" }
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

      # Verificar se já existe uma tentativa (primeira tentativa já foi salva)
      @existing_attempt = @topic_exercise.topic_exercise_attempts.find_by(user: current_user)
    end

    def save_exercise_result
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        render json: { success: false, error: 'Acesso negado.' }, status: :forbidden
        return
      end

      topic_uid = params[:topic_uid]
      @topic_exercise = @trail.topic_exercises.find_by(topic_uid: topic_uid)
      
      unless @topic_exercise
        render json: { success: false, error: 'Exercício não encontrado.' }, status: :not_found
        return
      end

      # Verificar se já existe uma tentativa (apenas a primeira é salva)
      existing_attempt = @topic_exercise.topic_exercise_attempts.find_by(user: current_user)
      if existing_attempt
        render json: { success: false, error: 'Tentativa já registrada. Apenas a primeira tentativa é salva.' }, status: :unprocessable_entity
        return
      end

      # Parâmetros da tentativa
      score = params[:score].to_i
      correct_answers = params[:correct_answers].to_i
      wrong_answers = params[:wrong_answers].to_i
      total_questions = params[:total_questions].to_i
      user_answers = params[:user_answers] || {}

      # Criar a tentativa
      attempt = @topic_exercise.topic_exercise_attempts.create!(
        user: current_user,
        score: score,
        correct_answers: correct_answers,
        wrong_answers: wrong_answers,
        total_questions: total_questions,
        user_answers: user_answers
      )

      # Ganhar XP baseado na nota (apenas questões corretas)
      # XP = número de questões corretas * 10
      xp_gained = correct_answers * 10
      current_user.add_experience(xp_gained)

      # Marcar tópico como concluído
      TrailDone.find_or_create_by(user: current_user, code: topic_uid)

      render json: { success: true, attempt: attempt, xp_gained: xp_gained }
    rescue ActiveRecord::RecordInvalid => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    rescue => e
      Rails.logger.error "[Employee::TrailsController#save_exercise_result] Erro: #{e.message}"
      render json: { success: false, error: 'Erro ao salvar resultado.' }, status: :internal_server_error
    end

    def generate_point_explanation
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        render json: { success: false, error: 'Acesso negado.' }, status: :forbidden
        return
      end

      topic_uid = params[:topic_uid]
      ponto = params[:ponto]
      contexto = params[:contexto] || ''
      
      @topic_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      unless @topic_summary
        render json: { success: false, error: 'Explicação não encontrada.' }, status: :not_found
        return
      end

      # Verificar se já existe uma explicação gerada por este employee para este ponto
      existing_explanation = @topic_summary.topic_point_explanations.find_by(user: current_user, ponto: ponto)
      if existing_explanation
        render json: { 
          success: true, 
          explicacao: existing_explanation.explicacao
        }
        return
      end

      # Gerar explicação sobre o ponto específico
      service = GenerateTopicSummary.new(
        subject: @topic_summary.subject,
        content: "#{@topic_summary.content} - #{ponto}",
        size: 'curto',
        observations: "Explique detalhadamente sobre: #{ponto}. Contexto: #{contexto}",
        timeout: 90
      )

      result = service.call

      if result[:success] && result[:result]['conteudo']&.first
        # Retorna apenas a primeira explicação do resultado
        explicacao = result[:result]['conteudo'].find { |item| item['tipo'] == 'explicacao' }
        if explicacao
          # Salvar a explicação para este employee
          point_explanation = @topic_summary.topic_point_explanations.create!(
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
          render json: { success: false, error: 'Não foi possível gerar a explicação.' }
        end
      else
        render json: { success: false, error: result[:error] || 'Erro ao gerar explicação.' }
      end
    end

    def save_summary_result
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        render json: { success: false, error: 'Acesso negado.' }, status: :forbidden
        return
      end

      topic_uid = params[:topic_uid]
      @topic_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      
      unless @topic_summary
        render json: { success: false, error: 'Explicação não encontrada.' }, status: :not_found
        return
      end

      # Verificar se já existe uma tentativa (apenas a primeira é salva)
      existing_attempt = @topic_summary.topic_summary_attempts.find_by(user: current_user)
      if existing_attempt
        render json: { success: false, error: 'Tentativa já registrada. Apenas a primeira tentativa é salva.' }, status: :unprocessable_entity
        return
      end

      # Parâmetros da tentativa
      correct_answers = params[:correct_answers].to_i
      total_questions = params[:total_questions].to_i
      user_answers = params[:user_answers] || {}

      # Criar a tentativa
      attempt = @topic_summary.topic_summary_attempts.create!(
        user: current_user,
        correct_answers: correct_answers,
        total_questions: total_questions,
        user_answers: user_answers
      )

      # Ganhar XP baseado na quantidade de acertos
      # XP = número de questões corretas * 10
      xp_gained = correct_answers * 10
      current_user.add_experience(xp_gained)

      # Marcar tópico como concluído
      TrailDone.find_or_create_by(user: current_user, code: topic_uid)

      render json: { success: true, attempt: attempt, xp_gained: xp_gained }
    rescue ActiveRecord::RecordInvalid => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    rescue => e
      Rails.logger.error "[Employee::TrailsController#save_summary_result] Erro: #{e.message}"
      render json: { success: false, error: 'Erro ao salvar resultado.' }, status: :internal_server_error
    end

    def trail_ranking
      # Verificar se o employee tem acesso a esta trilha
      unless has_access_to_trail?(@trail)
        redirect_to employee_trails_path, alert: 'Você não tem acesso a esta trilha.'
        return
      end
      
      # Buscar todos os employees que têm acesso a esta trilha
      employee_ids = []
      
      # Employees diretamente vinculados à trilha
      employee_ids.concat(@trail.employees.pluck(:id))
      
      # Employees dos grupos vinculados à trilha
      @trail.employee_groups.each do |group|
        employee_ids.concat(group.employees.pluck(:id))
      end
      
      employee_ids = employee_ids.uniq
      
      # Calcular XP ganho na trilha para cada employee
      @trail_rankings = []
      
      employee_ids.each do |employee_id|
        employee = User.find_by(id: employee_id, user_type: :employee)
        next unless employee
        
        trail_xp = 0
        first_completion_time = nil
        
        # XP de topic_exercises
        @trail.topic_exercises.each do |exercise|
          attempt = exercise.topic_exercise_attempts.find_by(user: employee)
          if attempt
            trail_xp += attempt.correct_answers * 10
            if first_completion_time.nil? || attempt.created_at < first_completion_time
              first_completion_time = attempt.created_at
            end
          end
        end
        
        # XP de topic_summaries
        @trail.topic_summaries.each do |summary|
          attempt = summary.topic_summary_attempts.find_by(user: employee)
          if attempt
            trail_xp += attempt.correct_answers * 10
            if first_completion_time.nil? || attempt.created_at < first_completion_time
              first_completion_time = attempt.created_at
            end
          end
        end
        
        @trail_rankings << {
          employee: employee,
          xp: trail_xp,
          first_completion_time: first_completion_time || Time.current
        }
      end
      
      # Ordenar por XP (desc) e depois por first_completion_time (asc - quem chegou primeiro)
      @trail_rankings.sort_by! { |r| [-r[:xp], r[:first_completion_time].to_f] }
      
      # Calcular posição do usuário atual
      current_user_index = @trail_rankings.index { |r| r[:employee] == current_user }
      @current_user_position = current_user_index ? current_user_index + 1 : nil
      
      # Top 3 para o pódio (garantir que sempre seja um array)
      @top_users = @trail_rankings.first(3) || []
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

    def compute_level_progress
      xp = current_user.experience || 0

      # Função que retorna o XP total necessário para atingir o level x
      # xp_for_level(1) deve dar 0, xp_for_level(2) 100, xp_for_level(3) 200, etc
      def xp_for_level(x)
        (50.0 / 3) * (x**3 - 6*x**2 + 17*x - 12)
      end

      # Descobre qual é o level atual
      level = 1
      while xp >= xp_for_level(level + 1)
        level += 1
      end

      @current_level      = level
      @xp_current_level  = xp_for_level(level).to_i
      @xp_next_level     = xp_for_level(level + 1).to_i
      @xp_into_level     = xp - @xp_current_level
      @xp_to_next_level  = @xp_next_level - @xp_current_level
      # percentual (0..100) para a barra
      @level_progress    = @xp_to_next_level > 0 ? ((@xp_into_level.to_f / @xp_to_next_level) * 100).round : 0
    end
  end
end

