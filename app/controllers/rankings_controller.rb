class RankingsController < ApplicationController
  before_action :authenticate_user!

  def index
    # Buscar todos os employees relacionados ao admin atual (se for admin)
    # ou todos os employees que compartilham grupos/trilhas com o employee atual
    if current_user.admin?
      # Admin: buscar employees dos grupos dele + employees diretamente vinculados às trilhas dele
      employee_ids = []
      
      # Employees dos grupos do admin
      current_user.owned_employee_groups.each do |group|
        employee_ids.concat(group.employees.pluck(:id))
      end
      
      # Employees diretamente vinculados às trilhas do admin
      current_user.owned_trails.each do |trail|
        employee_ids.concat(trail.employees.pluck(:id))
      end
      
      # Remover duplicatas e incluir o próprio admin (se quiser)
      employee_ids = employee_ids.uniq
      
      @ranking_users = User.where(id: employee_ids, user_type: :employee)
                          .order(experience: :desc)
    else
      # Employee: buscar todos os employees que pertencem aos mesmos admins
      # Encontrar os admins através dos grupos e trilhas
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
      
      @ranking_users = User.where(id: employee_ids, user_type: :employee)
                          .order(experience: :desc)
    end
    
    # Calcular posição do usuário atual
    @current_user_position = @ranking_users.where('experience > ?', current_user.experience).count + 1
    
    # Top 3 para o pódio
    @top_users = @ranking_users.limit(3).to_a
  end
end

