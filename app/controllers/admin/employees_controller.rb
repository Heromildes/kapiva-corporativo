module Admin
  class EmployeesController < BaseController
    before_action :set_employee, only: [:show, :edit, :update, :destroy]

    def index
      # Buscar todos os funcionários (employees)
      @employees = User.where(user_type: :employee).order(created_at: :desc)
      
      # Filtrar por nome ou email se houver parâmetro de busca
      if params[:search].present?
        search_term = "%#{params[:search]}%"
        @employees = @employees.where("name ILIKE ? OR email ILIKE ?", search_term, search_term)
      end
    end

    def new
      @employee = User.new
    end

    def create
      email_param = params[:user]&.dig(:email) || params[:email]
      email = email_param.to_s.strip.downcase
      existing_employee = User.find_by(email: email)
      
      if existing_employee
        # Employee já existe
        if existing_employee.employee?
          redirect_to admin_employees_path, notice: 'Funcionário já cadastrado!'
        else
          redirect_to admin_employees_path, alert: 'Este email já está cadastrado como outro tipo de usuário.'
        end
        return
      end
      
      # Criar novo employee
      @employee = User.new(employee_params)
      @employee.email = email
      @employee.password = 'kapiva123'
      @employee.password_confirmation = 'kapiva123'
      @employee.user_type = :employee
      
      if @employee.save
        redirect_to admin_employees_path, notice: 'Funcionário cadastrado com sucesso!'
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @employee.update(employee_params)
        redirect_to admin_employees_path, notice: 'Funcionário atualizado com sucesso!'
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      # Remover o employee de todos os grupos
      @employee.employee_group_employees.destroy_all
      
      # Deletar o employee
      @employee.destroy
      redirect_to admin_employees_path, notice: 'Funcionário removido com sucesso!'
    end

    def show
      # Deixar vazio por enquanto
    end

    private

    def set_employee
      @employee = User.where(user_type: :employee).find(params[:id])
    rescue ActiveRecord::RecordNotFound
      redirect_to admin_employees_path, alert: 'Funcionário não encontrado.'
    end

    def employee_params
      # Não permitir atualização de email
      permitted = params.require(:user).permit(:name, :phone, :cargo_id)
      # Permitir email apenas na criação
      permitted[:email] = params[:user][:email] if action_name == 'create'
      permitted
    end
  end
end
