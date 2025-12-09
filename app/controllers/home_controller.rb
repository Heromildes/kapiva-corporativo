class HomeController < ApplicationController
  before_action :authenticate_user!
  
  def index
    if current_user.admin?
      # Buscar trilhas criadas pelo admin (ordenadas pela última criada)
      @trilhas = current_user.owned_trails.order(created_at: :desc).limit(3)
      
      # Buscar ranking real dos funcionários
      employee_ids = []
      current_user.owned_employee_groups.each do |group|
        employee_ids.concat(group.employees.pluck(:id))
      end
      current_user.owned_trails.each do |trail|
        employee_ids.concat(trail.employees.pluck(:id))
      end
      employee_ids = employee_ids.uniq
      
      # Buscar employees ordenados por experiência
      employees_ranking = User.where(user_type: :employee, id: employee_ids)
                             .order(experience: :desc)
                             .limit(5)
      
      @ranking_funcionarios = employees_ranking.map do |employee|
        xp = employee.experience || 0
        
        # Calcular nível baseado na experiência
        def xp_for_level(x)
          (50.0 / 3) * (x**3 - 6*x**2 + 17*x - 12)
        end
        
        level = 1
        while xp >= xp_for_level(level + 1)
          level += 1
        end
        
        {
          id: employee.id,
          nome: employee.name || employee.email,
          xp: xp,
          nivel: level
        }
      end
      
      # Buscar ações dos funcionários (exercícios e explicações)
      @acoes_funcionarios = []
      
      # Buscar employees do admin (dos grupos e trilhas)
      employee_ids = []
      current_user.owned_employee_groups.each do |group|
        employee_ids.concat(group.employees.pluck(:id))
      end
      current_user.owned_trails.each do |trail|
        employee_ids.concat(trail.employees.pluck(:id))
      end
      employee_ids = employee_ids.uniq
      
      # Buscar attempts de exercícios
      TopicExerciseAttempt.where(user_id: employee_ids)
                         .includes(:user, topic_exercise: :trail)
                         .order(created_at: :desc)
                         .limit(10)
                         .each do |attempt|
        @acoes_funcionarios << {
          funcionario: attempt.user.name,
          trilha: attempt.topic_exercise.trail.title,
          pontos: attempt.correct_answers * 10,
          numero_questoes: "#{attempt.correct_answers}/#{attempt.total_questions}",
          tipo: "Exercício",
          data: attempt.created_at
        }
      end
      
      # Buscar attempts de explicações
      TopicSummaryAttempt.where(user_id: employee_ids)
                         .includes(:user, topic_summary: :trail)
                         .order(created_at: :desc)
                         .limit(10)
                         .each do |attempt|
        @acoes_funcionarios << {
          funcionario: attempt.user.name,
          trilha: attempt.topic_summary.trail.title,
          pontos: attempt.correct_answers * 10,
          numero_questoes: "#{attempt.correct_answers}/#{attempt.total_questions}",
          tipo: "Explicação",
          data: attempt.created_at
        }
      end
      
      # Ordenar por data (mais recente primeiro) e limitar a 10
      @acoes_funcionarios.sort_by! { |acao| -acao[:data].to_i }
      @acoes_funcionarios = @acoes_funcionarios.first(10)
      
      # Buscar funcionários que não fizeram nada (sem attempts)
      employee_ids = []
      current_user.owned_employee_groups.each do |group|
        employee_ids.concat(group.employees.pluck(:id))
      end
      current_user.owned_trails.each do |trail|
        employee_ids.concat(trail.employees.pluck(:id))
      end
      employee_ids = employee_ids.uniq
      
      # Buscar IDs de employees que têm pelo menos um attempt
      employees_com_atividade_ids = []
      employees_com_atividade_ids.concat(TopicExerciseAttempt.where(user_id: employee_ids).pluck(:user_id))
      employees_com_atividade_ids.concat(TopicSummaryAttempt.where(user_id: employee_ids).pluck(:user_id))
      employees_com_atividade_ids = employees_com_atividade_ids.uniq
      
      # Funcionários travados = todos os employees menos os que têm atividade
      funcionarios_travados_ids = employee_ids - employees_com_atividade_ids
      
      @funcionarios_travados = User.where(user_type: :employee, id: funcionarios_travados_ids)
                                   .order(:name)
                                   .limit(10)
                                   .map do |employee|
        {
          id: employee.id,
          nome: employee.name || employee.email,
          trilha: nil,
          ultima_atividade: nil,
          progresso: 0
        }
      end
    else
      # Employee dashboard
      # Calcular progresso de nível
      compute_level_progress
    end
  end

  private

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
