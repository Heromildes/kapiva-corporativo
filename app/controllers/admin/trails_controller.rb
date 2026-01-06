require 'set'

module Admin
  class TrailsController < BaseController
    before_action :set_trail, only: [:show, :edit, :update, :destroy, :create_step, :update_step, :delete_step, :create_module, :update_module, :delete_module, :create_topic, :update_topic, :delete_topic, :toggle_topic, :generate_summary, :show_summary, :show_audio_summary, :generate_audio, :check_audio_status, :generate_point_explanation, :generate_exercise, :show_exercise, :check_generation_status, :trail_ranking]

    def index
      # Apenas trilhas que já foram completamente geradas (summaries_generated_at presente)
      @trails = current_user.owned_trails.where.not(summaries_generated_at: nil).recent
    end

    def new
      @trail = current_user.owned_trails.build
    end

    def create
      @trail = current_user.owned_trails.build(trail_params)
      
      # Converter steps de string JSON para array se necessário
      if @trail.steps.is_a?(String)
        @trail.steps = JSON.parse(@trail.steps) rescue []
      end
      
      if @trail.save
        # Processar compartilhamento com colaboradores e grupos
        share_targets = params[:share_targets].present? ? params[:share_targets].reject(&:blank?) : []
        
        selected_employee_ids = []
        selected_employee_group_ids = []
        
        share_targets.each do |target|
          if target.start_with?('employee_group_')
            selected_employee_group_ids << target.sub('employee_group_', '').to_i
          elsif target.start_with?('employee_')
            selected_employee_ids << target.sub('employee_', '').to_i
          end
        end
        
        # Compartilhar com grupos de colaboradores
        selected_employee_group_ids.each do |group_id|
          group = current_user.owned_employee_groups.find_by(id: group_id)
          next unless group
          TrailEmployeeGroup.create(trail: @trail, employee_group: group)
        end
        
        # Compartilhar com colaboradores individuais
        selected_employee_ids.each do |employee_id|
          employee = User.where(user_type: :employee).find_by(id: employee_id)
          next unless employee
          TrailEmployee.create(trail: @trail, employee: employee)
        end
        
        redirect_to edit_admin_trail_path(@trail), notice: 'Trilha criada com sucesso!'
      else
        render :new, status: :unprocessable_entity
      end
    end

    def show
      respond_to do |format|
        format.html do
          # Extract topic IDs from steps for future use with summaries/exercise_lists
          topic_ids = []
          (@trail.steps || []).each do |step|
            (step['modules'] || []).each do |module_item|
              (module_item['topics'] || []).each do |topic|
                topic_ids << (topic[:id] || topic['id']).to_s
              end
            end
          end
          
          # Load topic attachments for PDFs
          @topic_attachments = {}
          @trail.topic_attachments.each do |attachment|
            @topic_attachments[attachment.topic_uid] = attachment
          end
          
          # Load completed topics
          @completed_topics = Set.new(current_user.trail_dones.where(code: topic_ids).pluck(:code))
          
          # Load topic summaries
          @generated_summaries = {}
          @trail.topic_summaries.each do |summary|
            @generated_summaries[summary.topic_uid] = summary
          end
          
          # Load topic exercises
          @generated_exercises = {}
          @trail.topic_exercises.each do |exercise|
            @generated_exercises[exercise.topic_uid] = exercise
          end
          
          # Verificar se está gerando explicações
          @generating = params[:generating] == 'true'
        end
        format.json do
          render json: {
            title: @trail.title,
            description: @trail.description,
            steps: @trail.steps || []
          }
        end
      end
    end
    
    def check_generation_status
      # Verificar se todas as explicações e exercícios foram gerados
      # Contar quantos tópicos de explicação e exercício existem
      total_explanation_topics = 0
      total_exercise_topics = 0
      
      (@trail.steps || []).each do |step|
        (step['modules'] || []).each do |module_item|
          (module_item['topics'] || []).each do |topic|
            category = topic[:category] || topic['category']
            if category == 'explanation'
              total_explanation_topics += 1
            elsif category == 'exercise'
              total_exercise_topics += 1
            end
          end
        end
      end
      
      generated_summaries_count = @trail.topic_summaries.count
      generated_exercises_count = @trail.topic_exercises.count
      
      # Considera completo se summaries_generated_at foi definido OU se já gerou todas as explicações E exercícios
      completed = @trail.summaries_generated_at.present? || 
                  (total_explanation_topics > 0 && generated_summaries_count >= total_explanation_topics && 
                   total_exercise_topics > 0 && generated_exercises_count >= total_exercise_topics) ||
                  (total_explanation_topics == 0 && total_exercise_topics > 0 && generated_exercises_count >= total_exercise_topics) ||
                  (total_explanation_topics > 0 && generated_summaries_count >= total_explanation_topics && total_exercise_topics == 0)
      
      generated_count = generated_summaries_count + generated_exercises_count
      total = total_explanation_topics + total_exercise_topics
      
      render json: {
        completed: completed,
        generated: generated_count,
        total: total
      }
    end

    def edit
    end

    def update
      # Processar steps se vier como string JSON
      trail_params_hash = trail_params.to_h
      if trail_params_hash[:steps].is_a?(String)
        begin
          parsed_steps = JSON.parse(trail_params_hash[:steps])
          # Normalizar chaves para strings (garantir compatibilidade com validação)
          trail_params_hash[:steps] = normalize_steps_keys(parsed_steps)
        rescue JSON::ParserError => e
          Rails.logger.error "[TrailsController#update] Erro ao parsear steps: #{e.message}"
          Rails.logger.error "[TrailsController#update] Steps recebido: #{trail_params_hash[:steps].inspect}"
          respond_to do |format|
            format.html { render :edit, status: :unprocessable_entity, alert: 'Erro ao processar estrutura da trilha.' }
            format.json { render json: { success: false, errors: ['Erro ao processar estrutura da trilha.'] }, status: :unprocessable_entity }
          end
          return
        end
      end
      
      if @trail.update(trail_params_hash)
        # Processar compartilhamento com colaboradores e grupos
        share_targets = params[:share_targets].present? ? params[:share_targets].reject(&:blank?) : []
        
        # Remover compartilhamentos existentes
        @trail.trail_employees.destroy_all
        @trail.trail_employee_groups.destroy_all
        
        selected_employee_ids = []
        selected_employee_group_ids = []
        
        share_targets.each do |target|
          if target.start_with?('employee_group_')
            selected_employee_group_ids << target.sub('employee_group_', '').to_i
          elsif target.start_with?('employee_')
            selected_employee_ids << target.sub('employee_', '').to_i
          end
        end
        
        # Compartilhar com grupos de colaboradores
        selected_employee_group_ids.each do |group_id|
          group = current_user.owned_employee_groups.find_by(id: group_id)
          next unless group
          TrailEmployeeGroup.create(trail: @trail, employee_group: group)
        end
        
        # Compartilhar com colaboradores individuais
        selected_employee_ids.each do |employee_id|
          employee = User.where(user_type: :employee).find_by(id: employee_id)
          next unless employee
          TrailEmployee.create(trail: @trail, employee: employee)
        end
        
        respond_to do |format|
          format.html { redirect_to admin_trail_path(@trail), notice: 'Trilha atualizada com sucesso!' }
          format.json { render json: { success: true } }
        end
      else
        Rails.logger.error "[TrailsController#update] Erro ao atualizar trilha: #{@trail.errors.full_messages.join(', ')}"
        Rails.logger.error "[TrailsController#update] Trail params: #{trail_params_hash.inspect}"
        respond_to do |format|
          format.html { render :edit, status: :unprocessable_entity }
          format.json { render json: { success: false, errors: @trail.errors.full_messages }, status: :unprocessable_entity }
        end
      end
    end

    def destroy
      @trail.destroy
      redirect_to admin_trails_path, notice: 'Trilha removida com sucesso!'
    end

    def generate_api
      # Montagem dos atributos
      attrs = {
        subject: params[:subject],
        size: params[:size],
        observations: params[:observations]
      }

      # Geração da trilha
      result = GenerateTrail.new(**attrs.symbolize_keys).call

      if result[:success]
        # Criar a trilha a partir do resultado da IA
        trail = current_user.owned_trails.build(
          title: attrs[:subject],
          steps: result[:result]['steps'],
          published: false
        )
        
        if trail.save
          # Processar compartilhamento com colaboradores e grupos
          share_targets = params[:share_targets].present? ? params[:share_targets].reject(&:blank?) : []
          
          selected_employee_ids = []
          selected_employee_group_ids = []
          
          share_targets.each do |target|
            if target.start_with?('employee_group_')
              selected_employee_group_ids << target.sub('employee_group_', '').to_i
            elsif target.start_with?('employee_')
              selected_employee_ids << target.sub('employee_', '').to_i
            end
          end
          
          # Compartilhar com grupos de colaboradores
          selected_employee_group_ids.each do |group_id|
            group = current_user.owned_employee_groups.find_by(id: group_id)
            next unless group
            TrailEmployeeGroup.create(trail: trail, employee_group: group)
          end
          
          # Compartilhar com colaboradores individuais
          selected_employee_ids.each do |employee_id|
            employee = User.where(user_type: :employee).find_by(id: employee_id)
            next unless employee
            TrailEmployee.create(trail: trail, employee: employee)
          end
          
          # Iniciar job em background para gerar explicações, exercícios e áudios
          GenerateTrailSummariesJob.perform_later(trail.id, current_user.id)
          
          flash[:notice] = "Trilha gerada com sucesso! Gerando explicações, exercícios e áudios..."
          redirect_to admin_trail_path(trail, generating: true)
        else
          Rails.logger.error "Erro ao salvar trilha: #{trail.errors.full_messages.join(', ')}"
          flash[:error] = "Ocorreu um erro ao salvar a trilha. Tente novamente."
          redirect_to admin_trails_path
        end
      else
        Rails.logger.error "Erro na API: #{result[:error]}"
        flash[:error] = "Ocorreu um erro ao gerar a trilha: #{result[:error]}"
        redirect_to admin_trails_path
      end
    end

    # AJAX Methods for live editing
    def create_step
      steps = @trail.steps || []
      
      new_step = {
        id: Time.now.to_i,
        name: params[:name] || "Novo Passo",
        description: params[:description] || "",
        color: params[:color] || "success",
        modules: []
      }
      
      steps << new_step
      
      if @trail.update(steps: steps)
        render json: { success: true, step: new_step }
      else
        render json: { success: false, error: @trail.errors.full_messages.join(', ') }, status: :unprocessable_entity
      end
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end
    
    def update_step
      steps = @trail.steps || []
      step_id = params[:step_id].to_i
      
      step = steps.find { |s| (s[:id] || s['id']).to_i == step_id }
      if step
        step['name'] = params[:name] if params[:name]
        step['description'] = params[:description] if params[:description]
        step['color'] = params[:color] if params[:color]
        
        @trail.update(steps: steps)
        render json: { success: true, step: step }
      else
        render json: { success: false, error: 'Step not found' }, status: :not_found
      end
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end
    
    def delete_step
      steps = @trail.steps || []
      step_id = params[:step_id].to_i
      
      steps.reject! { |s| (s[:id] || s['id']).to_i == step_id }
      @trail.update(steps: steps)
      
      render json: { success: true }
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end
    
    def create_module
      steps = @trail.steps || []
      step_id = params[:step_id].to_i
      
      step = steps.find { |s| (s[:id] || s['id']).to_i == step_id }
      if step
        step['modules'] ||= []
        new_module = {
          id: "module_#{Time.now.to_i}",
          title: params[:title] || "Novo Módulo",
          topics: []
        }
        step['modules'] << new_module
        
        @trail.update(steps: steps)
        render json: { success: true, module: new_module }
      else
        render json: { success: false, error: 'Step not found' }, status: :not_found
      end
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end
    
    def update_module
      steps = @trail.steps || []
      step_id = params[:step_id].to_i
      module_id = params[:module_id]
      
      step = steps.find { |s| (s[:id] || s['id']).to_i == step_id }
      if step
        mod = (step['modules'] || []).find { |m| (m[:id] || m['id']) == module_id }
        if mod
          mod['title'] = params[:title] if params[:title]
          
          @trail.update(steps: steps)
          render json: { success: true, module: mod }
        else
          render json: { success: false, error: 'Module not found' }, status: :not_found
        end
      else
        render json: { success: false, error: 'Step not found' }, status: :not_found
      end
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end
    
    def delete_module
      steps = @trail.steps || []
      step_id = params[:step_id].to_i
      module_id = params[:module_id]
      
      step = steps.find { |s| (s[:id] || s['id']).to_i == step_id }
      if step
        step['modules']&.reject! { |m| (m[:id] || m['id']) == module_id }
        
        @trail.update(steps: steps)
        render json: { success: true }
      else
        render json: { success: false, error: 'Step not found' }, status: :not_found
      end
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end
    
    def create_topic
      steps = @trail.steps || []
      step_id = params[:step_id].to_i
      module_id = params[:module_id]
      
      step = steps.find { |s| (s[:id] || s['id']).to_i == step_id }
      if step
        mod = (step['modules'] || []).find { |m| (m[:id] || m['id']) == module_id }
        if mod
          mod['topics'] ||= []
          new_topic = {
            id: "topic_#{Time.now.to_i}",
            title: params[:title] || "Novo Tópico",
            category: params[:category] || "explanation",
            link: normalize_link(params[:link])
          }.compact
          
          mod['topics'] << new_topic
          
          # Handle PDF upload if present
          if params[:pdf].present?
            # Validar tamanho do arquivo (200 MB máximo)
            if params[:pdf].size > 200.megabytes
              render json: { success: false, error: 'O arquivo PDF deve ter no máximo 200 MB' }, status: :unprocessable_entity
              return
            end
            
            attachment = TopicAttachment.new(
              trail_id: @trail.id, 
              topic_uid: new_topic[:id]
            )
            attachment.pdf.attach(params[:pdf])
            unless attachment.save
              render json: { success: false, error: attachment.errors.full_messages.join(', ') }, status: :unprocessable_entity
              return
            end
          end
          
          @trail.update(steps: steps)
          render json: { success: true, topic: new_topic }
        else
          render json: { success: false, error: 'Module not found' }, status: :not_found
        end
      else
        render json: { success: false, error: 'Step not found' }, status: :not_found
      end
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end
    
    def update_topic
      steps = @trail.steps || []
      step_id = params[:step_id].to_i
      module_id = params[:module_id]
      topic_id = params[:topic_id]
      
      step = steps.find { |s| (s[:id] || s['id']).to_i == step_id }
      if step
        mod = (step['modules'] || []).find { |m| (m[:id] || m['id']) == module_id }
        if mod
          topic = (mod['topics'] || []).find { |t| (t[:id] || t['id']) == topic_id }
          if topic
            topic['title'] = params[:title] if params[:title]
            topic['category'] = params[:category] if params[:category]
            topic['link'] = normalize_link(params[:link]) if params[:link]
            
            # Handle PDF upload if present
            if params[:pdf].present?
              # Validar tamanho do arquivo (200 MB máximo)
              if params[:pdf].size > 200.megabytes
                render json: { success: false, error: 'O arquivo PDF deve ter no máximo 200 MB' }, status: :unprocessable_entity
                return
              end
              
              attachment = TopicAttachment.find_or_initialize_by(
                trail_id: @trail.id,
                topic_uid: topic_id
              )
              
              attachment.pdf.attach(params[:pdf])
              unless attachment.save
                render json: { success: false, error: attachment.errors.full_messages.join(', ') }, status: :unprocessable_entity
                return
              end
            end
            
            @trail.update(steps: steps)
            render json: { success: true, topic: topic }
          else
            render json: { success: false, error: 'Topic not found' }, status: :not_found
          end
        else
          render json: { success: false, error: 'Module not found' }, status: :not_found
        end
      else
        render json: { success: false, error: 'Step not found' }, status: :not_found
      end
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end
    
    def delete_topic
      steps = @trail.steps || []
      step_id = params[:step_id].to_i
      module_id = params[:module_id]
      topic_id = params[:topic_id]
      
      step = steps.find { |s| (s[:id] || s['id']).to_i == step_id }
      if step
        mod = (step['modules'] || []).find { |m| (m[:id] || m['id']) == module_id }
        if mod
          mod['topics']&.reject! { |t| (t[:id] || t['id']) == topic_id }
          
          @trail.update(steps: steps)
          render json: { success: true }
        else
          render json: { success: false, error: 'Module not found' }, status: :not_found
        end
      else
        render json: { success: false, error: 'Step not found' }, status: :not_found
      end
    rescue => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end

    def toggle_topic
      topic_id = params[:topic_id]
      step_id = params[:step_id]
      module_id = params[:module_id]
      
      if current_user.trail_dones.exists?(code: topic_id)
        current_user.trail_dones.find_by(code: topic_id).destroy
      else
        current_user.trail_dones.create(code: topic_id)
      end
      
      # Redirect with parameters to keep accordion open
      redirect_to admin_trail_path(@trail, step_id: step_id, module_id: module_id) + "#module_#{module_id}"
    end

    def generate_summary
      topic_uid = params[:topic_uid] || params[:code]
      
      # Verificar se já existe summary para este tópico
      existing_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      if existing_summary
        redirect_to show_summary_admin_trail_path(@trail, topic_uid: topic_uid), notice: 'Explicação já existe para este tópico.'
        return
      end

      # Buscar informações do tópico
      topic = find_topic_in_steps(topic_uid)
      unless topic
        redirect_to admin_trail_path(@trail), alert: 'Tópico não encontrado.'
        return
      end

      # Gerar summary usando o serviço
      service = GenerateTopicSummary.new(
        subject: @trail.title,
        content: topic[:title] || topic['title'],
        size: params[:size] || 'curto',
        observations: params[:observations] || '',
        timeout: 90
      )

      result = service.call

      Rails.logger.info "[TrailsController#generate_summary] Result: #{result.inspect}"

      if result[:success]
        # Criar o TopicSummary
        topic_summary = @trail.topic_summaries.create!(
          topic_uid: topic_uid,
          subject: @trail.title,
          content: topic[:title] || topic['title'],
          size: params[:size] || 'curto',
          observations: params[:observations] || '',
          result: result[:result],
          owner: current_user
        )

        redirect_to show_summary_admin_trail_path(@trail, topic_uid: topic_uid), notice: 'Explicação gerada com sucesso!'
      else
        Rails.logger.error "[TrailsController#generate_summary] Erro: #{result[:error]}"
        redirect_to admin_trail_path(@trail), alert: "Erro ao gerar explicação: #{result[:error]}"
      end
    end

    def show_summary
      topic_uid = params[:topic_uid]
      @topic_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      
      unless @topic_summary
        redirect_to admin_trail_path(@trail), alert: 'Explicação não encontrada.'
        return
      end

      # Buscar informações do tópico para contexto
      @topic = find_topic_in_steps(topic_uid)
    end

    def show_audio_summary
      topic_uid = params[:topic_uid]
      @topic_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      
      unless @topic_summary
        redirect_to admin_trail_path(@trail), alert: 'Explicação não encontrada.'
        return
      end

      # Se os áudios não existem, mostra página de loading e inicia geração em background
      unless @topic_summary.audios.attached?
        # Verifica se já está gerando (pode ter um campo de status no futuro)
        # Por enquanto, apenas mostra a página de loading
        @generating = true
        # Inicia a geração em background (via AJAX)
        return
      end

      # Buscar informações do tópico para contexto
      @topic = find_topic_in_steps(topic_uid)
    end

    def generate_audio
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
        render json: { success: true, audio_ready: true, url: show_audio_summary_admin_trail_path(@trail, topic_uid: topic_uid) }
        return
      end

      # Gera o áudio
      service = GenerateTopicAudio.new(topic_summary: @topic_summary)
      result = service.call

      if result[:success]
        render json: { success: true, audio_ready: true, url: show_audio_summary_admin_trail_path(@trail, topic_uid: topic_uid) }
      else
        render json: { success: false, error: result[:error] }, status: :unprocessable_entity
      end
    end

    def check_audio_status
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
        render json: { success: true, audio_ready: true, url: show_audio_summary_admin_trail_path(@trail, topic_uid: topic_uid) }
      else
        render json: { success: true, audio_ready: false, progress: "#{audio_count}/#{explanation_count}" }
      end
    end

    def generate_exercise
      topic_uid = params[:topic_uid] || params[:code]

      # Verificar se já existe exercício para este tópico
      existing_exercise = @trail.topic_exercises.find_by(topic_uid: topic_uid)
      if existing_exercise
        redirect_to show_exercise_admin_trail_path(@trail, topic_uid: topic_uid), notice: 'Exercício já existe para este tópico.'
        return
      end

      # Buscar informações do tópico
      topic = find_topic_in_steps(topic_uid)
      unless topic
        redirect_to admin_trail_path(@trail), alert: 'Tópico não encontrado.'
        return
      end

      service = GenerateTopicExercise.new(
        subject: @trail.title,
        content: topic[:title] || topic['title'],
        timeout: 90
      )

      result = service.call

      if result[:success]
        topic_exercise = @trail.topic_exercises.create!(
          topic_uid: topic_uid,
          subject: @trail.title,
          content: topic[:title] || topic['title'],
          result: result[:result],
          owner: current_user
        )

        redirect_to show_exercise_admin_trail_path(@trail, topic_uid: topic_uid), notice: 'Exercícios gerados com sucesso!'
      else
        Rails.logger.error "[TrailsController#generate_exercise] Erro: #{result[:error]}"
        redirect_to admin_trail_path(@trail), alert: "Erro ao gerar exercícios: #{result[:error]}"
      end
    end

    def show_exercise
      topic_uid = params[:topic_uid]
      @topic_exercise = @trail.topic_exercises.find_by(topic_uid: topic_uid)
      
      unless @topic_exercise
        redirect_to admin_trail_path(@trail), alert: 'Exercício não encontrado.'
        return
      end

      @topic = find_topic_in_steps(topic_uid)
    end

    def generate_point_explanation
      topic_uid = params[:topic_uid]
      ponto = params[:ponto]
      contexto = params[:contexto] || ''
      
      @topic_summary = @trail.topic_summaries.find_by(topic_uid: topic_uid)
      unless @topic_summary
        render json: { success: false, error: 'Explicação não encontrada.' }, status: :not_found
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
          render json: { 
            success: true, 
            explicacao: {
              titulo: explicacao['titulo'] || ponto,
              texto: explicacao['texto'],
              pontos: explicacao['pontos'] || []
            }
          }
        else
          render json: { success: false, error: 'Não foi possível gerar a explicação.' }
        end
      else
        render json: { success: false, error: result[:error] || 'Erro ao gerar explicação.' }
      end
    end

    def trail_ranking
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

    def find_topic_in_steps(topic_uid)
      (@trail.steps || []).each do |step|
        (step['modules'] || []).each do |module_item|
          (module_item['topics'] || []).each do |topic|
            topic_id = (topic[:id] || topic['id']).to_s
            return topic if topic_id == topic_uid.to_s
          end
        end
      end
      nil
    end

    def set_trail
      @trail = current_user.owned_trails.find(params[:id])
    rescue ActiveRecord::RecordNotFound
      redirect_to admin_trails_path, alert: 'Trilha não encontrada.'
    end

    def trail_params
      params.require(:trail).permit(:title, :description, :published, :steps)
    end

    def normalize_link(link)
      return nil if link.blank?
      
      link = link.strip
      unless link.match?(/^https?:\/\//)
        link = "https://#{link}"
      end
      link
    end

    def normalize_steps_keys(steps)
      return steps unless steps.is_a?(Array)
      
      steps.map do |step|
        normalized_step = {}
        step.each do |key, value|
          string_key = key.to_s
          if string_key == 'modules' && value.is_a?(Array)
            normalized_step[string_key] = value.map do |module_item|
              normalized_module = {}
              module_item.each do |mod_key, mod_value|
                mod_string_key = mod_key.to_s
                if mod_string_key == 'topics' && mod_value.is_a?(Array)
                  normalized_module[mod_string_key] = mod_value.map do |topic|
                    topic.each_with_object({}) do |(topic_key, topic_value), memo|
                      memo[topic_key.to_s] = topic_value
                    end
                  end
                else
                  normalized_module[mod_string_key] = mod_value
                end
              end
              normalized_module
            end
          else
            normalized_step[string_key] = value
          end
        end
        normalized_step
      end
    end
  end
end
