class HomeController < ApplicationController
  before_action :authenticate_user!
  
  def index
    if current_user.admin?
      # Dados fake para dashboard do RH
      @trilhas = [
        {
          id: 1,
          nome: "Onboarding - Boas Práticas",
          funcionarios_atribuidos: 15,
          funcionarios_concluidos: 8,
          percentual_conclusao: 53.3,
          data_criacao: 5.days.ago
        },
        {
          id: 2,
          nome: "Segurança do Trabalho",
          funcionarios_atribuidos: 20,
          funcionarios_concluidos: 12,
          percentual_conclusao: 60.0,
          data_criacao: 10.days.ago
        },
        {
          id: 3,
          nome: "Compliance e Ética",
          funcionarios_atribuidos: 18,
          funcionarios_concluidos: 5,
          percentual_conclusao: 27.8,
          data_criacao: 3.days.ago
        }
      ]
      
      @ranking_funcionarios = [
        {
          id: 1,
          nome: "João Silva",
          trilha: "Onboarding - Boas Práticas",
          xp: 1250,
          nivel: 5,
          progresso: 85,
          nota_prova: 9.2
        },
        {
          id: 2,
          nome: "Maria Santos",
          trilha: "Segurança do Trabalho",
          xp: 1100,
          nivel: 4,
          progresso: 90,
          nota_prova: 8.8
        },
        {
          id: 3,
          nome: "Pedro Oliveira",
          trilha: "Compliance e Ética",
          xp: 980,
          nivel: 4,
          progresso: 75,
          nota_prova: 8.5
        },
        {
          id: 4,
          nome: "Ana Costa",
          trilha: "Onboarding - Boas Práticas",
          xp: 850,
          nivel: 3,
          progresso: 60,
          nota_prova: 7.5
        },
        {
          id: 5,
          nome: "Carlos Ferreira",
          trilha: "Segurança do Trabalho",
          xp: 720,
          nivel: 3,
          progresso: 45,
          nota_prova: 6.8
        }
      ]
      
      @notas_provas = [
        {
          id: 1,
          funcionario: "João Silva",
          trilha: "Onboarding - Boas Práticas",
          nota: 9.2,
          data_prova: 2.days.ago,
          status: "aprovado"
        },
        {
          id: 2,
          funcionario: "Maria Santos",
          trilha: "Segurança do Trabalho",
          nota: 8.8,
          data_prova: 1.day.ago,
          status: "aprovado"
        },
        {
          id: 3,
          funcionario: "Pedro Oliveira",
          trilha: "Compliance e Ética",
          nota: 8.5,
          data_prova: 3.days.ago,
          status: "aprovado"
        },
        {
          id: 4,
          funcionario: "Ana Costa",
          trilha: "Onboarding - Boas Práticas",
          nota: 7.5,
          data_prova: 4.days.ago,
          status: "aprovado"
        },
        {
          id: 5,
          funcionario: "Carlos Ferreira",
          trilha: "Segurança do Trabalho",
          nota: 4.5,
          data_prova: 5.days.ago,
          status: "reprovado"
        },
        {
          id: 6,
          funcionario: "Juliana Lima",
          trilha: "Compliance e Ética",
          nota: 6.2,
          data_prova: 6.days.ago,
          status: "aprovado"
        }
      ]
      
      @funcionarios_travados = [
        {
          id: 1,
          nome: "Roberto Alves",
          trilha: "Onboarding - Boas Práticas",
          ultima_atividade: 7.days.ago,
          progresso: 30
        },
        {
          id: 2,
          nome: "Fernanda Souza",
          trilha: "Segurança do Trabalho",
          ultima_atividade: 5.days.ago,
          progresso: 25
        }
      ]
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
