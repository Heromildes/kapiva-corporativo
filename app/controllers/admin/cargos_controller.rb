module Admin
  class CargosController < BaseController
    before_action :set_cargo, only: [:show, :update, :destroy]

    def index
      @cargos = Cargo.order(created_at: :desc)
    end

    def show
      @employees = @cargo.employees.order(created_at: :desc)
    end


    def update
      if @cargo.update(cargo_params)
        redirect_to admin_cargos_path, notice: 'Cargo atualizado com sucesso!'
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def create
      @cargo = Cargo.new(cargo_params)
      
      if @cargo.save
        redirect_to admin_cargos_path, notice: 'Cargo cadastrado com sucesso!'
      else
        redirect_to admin_cargos_path, alert: "Erro ao cadastrar cargo: #{@cargo.errors.full_messages.join(', ')}"
      end
    end

    def destroy
      if @cargo.employees.any?
        redirect_to admin_cargos_path, alert: 'Não é possível excluir este cargo pois existem colaboradores associados a ele.'
      else
        @cargo.destroy
        redirect_to admin_cargos_path, notice: 'Cargo removido com sucesso!'
      end
    end

    private

    def set_cargo
      @cargo = Cargo.find(params[:id])
    rescue ActiveRecord::RecordNotFound
      redirect_to admin_cargos_path, alert: 'Cargo não encontrado.'
    end

    def cargo_params
      params.require(:cargo).permit(:name, :color)
    end
  end
end

