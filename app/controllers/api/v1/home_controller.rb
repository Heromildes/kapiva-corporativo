module Api
  module V1
    class HomeController < BaseController
      def index
        # Calcular progresso de nível
        level_data = compute_level_progress
        
        # Buscar trilhas compartilhadas (já está no trails_controller, mas vamos incluir aqui também)
        # Buscar ranking mensal dos funcionários
        admin_ids = []
        current_user.employee_groups.each do |group|
          admin_ids << group.owner_id if group.owner&.admin?
        end
        current_user.trails.each do |trail|
          admin_ids << trail.owner_id if trail.owner&.admin?
        end
        admin_ids = admin_ids.uniq
        
        # Buscar todos os employees desses admins
        employee_ids = []
        admin_ids.each do |admin_id|
          admin = User.find_by(id: admin_id)
          next unless admin&.admin?
          
          admin.owned_employee_groups.each do |group|
            employee_ids.concat(group.employees.pluck(:id))
          end
          
          admin.owned_trails.each do |trail|
            employee_ids.concat(trail.employees.pluck(:id))
          end
        end
        
        # Incluir o próprio employee
        employee_ids << current_user.id
        employee_ids = employee_ids.uniq
        
        # Calcular início e fim do mês atual
        start_date = Date.current.beginning_of_month
        end_date = Date.current.end_of_month.end_of_day
        
        # Buscar employees e calcular XP mensal
        employees = User.where(user_type: :employee, id: employee_ids)
        
        employees_with_xp = employees.map do |employee|
          monthly_xp = 0
          
          # XP de topic_exercise_attempts no mês
          TopicExerciseAttempt.where(user: employee, created_at: start_date..end_date).each do |attempt|
            monthly_xp += attempt.correct_answers * 10
          end
          
          # XP de topic_summary_attempts no mês
          TopicSummaryAttempt.where(user: employee, created_at: start_date..end_date).each do |attempt|
            monthly_xp += attempt.correct_answers * 10
          end
          
          {
            employee: employee,
            monthly_xp: monthly_xp
          }
        end
        
        # Ordenar por XP mensal (desc) e pegar top 5
        employees_with_xp.sort_by! { |e| -e[:monthly_xp] }
        top_5 = employees_with_xp.first(5)
        
        ranking_funcionarios = top_5.map do |data|
          employee = data[:employee]
          xp = data[:monthly_xp]
          
          # Calcular nível baseado na experiência total (não mensal)
          def xp_for_level(x)
            (50.0 / 3) * (x**3 - 6*x**2 + 17*x - 12)
          end
          
          total_xp = employee.experience || 0
          level = 1
          while total_xp >= xp_for_level(level + 1)
            level += 1
          end
          
          {
            id: employee.id,
            nome: employee.name || employee.email,
            xp: xp,
            nivel: level
          }
        end
        
        # Buscar minhas ações (apenas do employee atual)
        minhas_acoes = []
        
        # Buscar attempts de exercícios
        TopicExerciseAttempt.where(user: current_user)
                           .includes(:topic_exercise)
                           .order(created_at: :desc)
                           .limit(5)
                           .each do |attempt|
          trail = attempt.topic_exercise.trail
          topic_name = find_topic_name_in_steps(trail, attempt.topic_exercise.topic_uid)
          minhas_acoes << {
            trilha: trail.title,
            topico: topic_name || 'Tópico desconhecido',
            pontos: attempt.correct_answers * 10,
            numero_questoes: "#{attempt.correct_answers}/#{attempt.total_questions}",
            data: attempt.created_at
          }
        end
        
        # Buscar attempts de explicações
        TopicSummaryAttempt.where(user: current_user)
                           .includes(:topic_summary)
                           .order(created_at: :desc)
                           .limit(5)
                           .each do |attempt|
          trail = attempt.topic_summary.trail
          topic_name = find_topic_name_in_steps(trail, attempt.topic_summary.topic_uid)
          minhas_acoes << {
            trilha: trail.title,
            topico: topic_name || 'Tópico desconhecido',
            pontos: attempt.correct_answers * 10,
            numero_questoes: "#{attempt.correct_answers}/#{attempt.total_questions}",
            data: attempt.created_at
          }
        end
        
        # Ordenar por data (mais recente primeiro) e limitar a 5
        minhas_acoes.sort_by! { |acao| -acao[:data].to_i }
        minhas_acoes = minhas_acoes.first(5)
        
        # Estatísticas do employee
        topicos_concluidos = TrailDone.where(user: current_user).distinct.count(:code)
        
        minhas_estatisticas = {
          topicos_concluidos: topicos_concluidos,
          total_pontos: current_user.experience || 0,
          nivel_atual: level_data[:current_level]
        }
        
        render json: {
          ranking_funcionarios: ranking_funcionarios,
          minhas_acoes: minhas_acoes,
          minhas_estatisticas: minhas_estatisticas
        }, status: :ok
      end
      
      private
      
      def compute_level_progress
        xp = current_user.experience || 0

        def xp_for_level(x)
          (50.0 / 3) * (x**3 - 6*x**2 + 17*x - 12)
        end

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

      def find_topic_name_in_steps(trail, topic_uid)
        (trail.steps || []).each do |step|
          (step['modules'] || []).each do |module_item|
            (module_item['topics'] || []).each do |topic|
              topic_id = (topic[:id] || topic['id']).to_s
              if topic_id == topic_uid.to_s
                return topic[:title] || topic['title'] || 'Tópico sem título'
              end
            end
          end
        end
        nil
      end
    end
  end
end

