# frozen_string_literal: true

require 'digest'

module Api
  module V1
    class SessionsController < ActionController::API
      include Devise::Controllers::SignInOut
      include Devise::Controllers::Helpers
      
      def create
        user = User.find_by(email: params[:email]&.downcase)
        
        if user && user.valid_password?(params[:password])
          # Verificar se é employee
          unless user.employee?
            render json: { error: 'Aplicativo apenas para funcionários' }, status: :forbidden
            return
          end
          
          # Gerar token de autenticação
          token = generate_auth_token(user)
          
          # Também fazer sign_in para compatibilidade com web
          sign_in(user)
          
          render json: {
            user: {
              id: user.id,
              email: user.email,
              name: user.name,
              user_type: user.user_type,
              role: user.role,
              experience: user.experience
            },
            token: token,
            message: 'Signed in successfully'
          }, status: :ok
        else
          render json: { error: 'Invalid email or password' }, status: :unauthorized
        end
      end
      
      def destroy
        if user_signed_in?
          sign_out(current_user)
          render json: { message: 'Signed out successfully' }, status: :ok
        else
          render json: { error: 'Not signed in' }, status: :unauthorized
        end
      end
      
      def show
        if user_signed_in?
          render json: {
            user: {
              id: current_user.id,
              email: current_user.email,
              name: current_user.name,
              user_type: current_user.user_type,
              role: current_user.role,
              experience: current_user.experience
            }
          }, status: :ok
        else
          render json: { error: 'Not authenticated' }, status: :unauthorized
        end
      end
      
      private
      
      def generate_auth_token(user)
        timestamp = Time.now.to_i
        hash = Digest::SHA256.hexdigest("#{user.id}:#{timestamp}:#{Rails.application.secret_key_base}")
        token_string = "#{user.id}:#{timestamp}:#{hash}"
        # Usar strict_encode64 para evitar quebras de linha
        Base64.strict_encode64(token_string)
      end
    end
  end
end

