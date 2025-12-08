module Admin
  class EmployeeGroupsController < BaseController
    before_action :set_employee_group, only: [:show, :edit, :update, :destroy, :remove_employee, :add_employee]

    def index
      @employee_groups = current_user.owned_employee_groups.recent
    end

    def show
      @employees = @employee_group.employees.order(created_at: :desc)
      # Busca todos os employees que ainda não estão no grupo
      @available_employees = User.where(user_type: :employee).where.not(id: @employees.pluck(:id)).order(:name)
    end

    def new
      @employee_group = current_user.owned_employee_groups.build
    end

    def create
      @employee_group = current_user.owned_employee_groups.build(employee_group_params)
      
      if @employee_group.save
        redirect_to admin_employee_group_path(@employee_group), notice: 'Grupo de colaboradores criado com sucesso!'
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @employee_group.update(employee_group_params)
        redirect_to admin_employee_group_path(@employee_group), notice: 'Grupo de colaboradores atualizado com sucesso!'
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @employee_group.destroy
      redirect_to admin_employee_groups_path, notice: 'Grupo de colaboradores removido com sucesso!'
    end

    def remove_employee
      employee = User.find(params[:employee_id])
      
      if @employee_group.remove_employee(employee)
        redirect_to admin_employee_group_path(@employee_group), notice: 'Funcionário removido do grupo!'
      else
        redirect_to admin_employee_group_path(@employee_group), alert: 'Não foi possível remover o funcionário.'
      end
    end

    def add_employee
      employee_id = params[:employee_id] || JSON.parse(request.body.read)['employee_id']
      employee = User.where(user_type: :employee).find(employee_id)
      
      if @employee_group.add_employee(employee)
        render json: { 
          success: true, 
          message: 'Funcionário adicionado ao grupo com sucesso!',
          employee: {
            id: employee.id,
            name: employee.name,
            email: employee.email,
            created_at: employee.created_at.strftime("%d/%m/%Y")
          }
        }
      else
        render json: { 
          success: false, 
          message: 'Não foi possível adicionar o funcionário ao grupo.' 
        }, status: :unprocessable_entity
      end
    rescue ActiveRecord::RecordNotFound
      render json: { 
        success: false, 
        message: 'Funcionário não encontrado.' 
      }, status: :not_found
    end

    private

    def set_employee_group
      @employee_group = current_user.owned_employee_groups.find(params[:id])
    rescue ActiveRecord::RecordNotFound
      redirect_to admin_employee_groups_path, alert: 'Grupo de colaboradores não encontrado.'
    end

    def employee_group_params
      params.require(:employee_group).permit(:name, :description)
    end
  end
end
