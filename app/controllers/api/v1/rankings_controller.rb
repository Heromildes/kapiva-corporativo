module Api
  module V1
    class RankingsController < BaseController
      def index
        # Determinar mês/ano para o ranking (padrão: mês atual)
        selected_month = params[:month]&.to_i || Date.current.month
        selected_year = params[:year]&.to_i || Date.current.year
        
        # Calcular início e fim do mês selecionado
        start_date = Date.new(selected_year, selected_month, 1).beginning_of_month
        end_date = start_date.end_of_month.end_of_day
        
        # Buscar todos os employees que compartilham grupos/trilhas com o employee atual
        admin_ids = []
        
        # Admins dos grupos que o employee pertence
        current_user.employee_groups.each do |group|
          admin_ids << group.owner_id if group.owner&.admin?
        end
        
        # Admins das trilhas que o employee tem acesso
        current_user.trails.each do |trail|
          admin_ids << trail.owner_id if trail.owner&.admin?
        end
        
        # Remover duplicatas
        admin_ids = admin_ids.uniq
        
        # Buscar todos os employees desses admins
        employee_ids = []
        
        admin_ids.each do |admin_id|
          admin = User.find_by(id: admin_id)
          next unless admin&.admin?
          
          # Employees dos grupos do admin
          admin.owned_employee_groups.each do |group|
            employee_ids.concat(group.employees.pluck(:id))
          end
          
          # Employees diretamente vinculados às trilhas do admin
          admin.owned_trails.each do |trail|
            employee_ids.concat(trail.employees.pluck(:id))
          end
        end
        
        # Incluir o próprio employee
        employee_ids << current_user.id
        
        # Remover duplicatas
        employee_ids = employee_ids.uniq
        
        employees = User.where(id: employee_ids, user_type: :employee)
        
        # Calcular XP mensal para cada employee
        ranking_users = employees.map do |employee|
          monthly_xp = 0
          first_completion_time = nil
          
          # XP de topic_exercise_attempts no mês
          TopicExerciseAttempt.where(user: employee, created_at: start_date..end_date).each do |attempt|
            xp_gained = attempt.correct_answers * 10
            monthly_xp += xp_gained
            if first_completion_time.nil? || attempt.created_at < first_completion_time
              first_completion_time = attempt.created_at
            end
          end
          
          # XP de topic_summary_attempts no mês
          TopicSummaryAttempt.where(user: employee, created_at: start_date..end_date).each do |attempt|
            xp_gained = attempt.correct_answers * 10
            monthly_xp += xp_gained
            if first_completion_time.nil? || attempt.created_at < first_completion_time
              first_completion_time = attempt.created_at
            end
          end
          
          {
            user: employee,
            monthly_xp: monthly_xp,
            first_completion_time: first_completion_time
          }
        end
        
        # Ordenar por XP mensal (desc) e depois por quem completou primeiro (asc)
        ranking_users.sort_by! { |r| [-r[:monthly_xp], r[:first_completion_time] || Time.current] }
        
        # Calcular posição do usuário atual
        current_user_data = ranking_users.find { |r| r[:user] == current_user }
        current_user_position = current_user_data ? ranking_users.index(current_user_data) + 1 : nil
        
        # Top 3 para o pódio
        top_users = ranking_users.first(3).map { |r| r[:user] }
        
        # Preparar lista de meses disponíveis para seleção
        available_months = []
        current_date = Date.current
        month_names_pt = {
          1 => 'Janeiro', 2 => 'Fevereiro', 3 => 'Março', 4 => 'Abril',
          5 => 'Maio', 6 => 'Junho', 7 => 'Julho', 8 => 'Agosto',
          9 => 'Setembro', 10 => 'Outubro', 11 => 'Novembro', 12 => 'Dezembro'
        }
        # Mostrar últimos 12 meses
        12.times do |i|
          date = current_date - i.months
          available_months << {
            month: date.month,
            year: date.year,
            label: "#{month_names_pt[date.month]} #{date.year}"
          }
        end
        
        # Formatar mês/ano atual para exibição
        current_month_label = "#{month_names_pt[selected_month]} #{selected_year}"
        
        render json: {
          ranking_users: ranking_users.map do |r|
            {
              id: r[:user].id,
              name: r[:user].name || r[:user].email,
              monthly_xp: r[:monthly_xp]
            }
          end,
          top_users: top_users.map do |user|
            {
              id: user.id,
              name: user.name || user.email
            }
          end,
          current_user_position: current_user_position,
          current_user_xp: current_user_data ? current_user_data[:monthly_xp] : 0,
          available_months: available_months,
          selected_month: selected_month,
          selected_year: selected_year,
          current_month_label: current_month_label
        }, status: :ok
      end
    end
  end
end

