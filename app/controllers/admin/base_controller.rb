module Admin
  class BaseController < ApplicationController
    before_action :authenticate_user!
    before_action :ensure_admin!

    private

    def ensure_admin!
      unless current_user.admin?
        redirect_to root_path, alert: 'Acesso negado. Apenas administradores podem acessar esta área.'
      end
    end
  end
end

