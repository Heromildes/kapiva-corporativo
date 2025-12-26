# frozen_string_literal: true

require 'digest'

module Api
  module V1
    class BaseController < ActionController::API
      include Devise::Controllers::Helpers
      
      before_action :authenticate_user_from_token!
      
      protected
      
      def authenticate_user_from_token!
        auth_header = request.headers['Authorization']
        Rails.logger.debug "Authorization header: #{auth_header.inspect}"
        
        # Se o header estiver nil, retornar 401 imediatamente
        if auth_header.nil? || auth_header.blank?
          Rails.logger.debug "Authorization header is nil or blank - returning 401"
          render json: { error: 'Unauthorized - No authorization header' }, status: :unauthorized
          return
        end
        
        token = auth_header&.split(' ')&.last
        
        if token
          Rails.logger.debug "Token extracted: #{token[0..20]}..." if token.length > 20
          # Decodificar o token (formato simples: user_id:timestamp:hash)
          begin
            decoded = Base64.decode64(token)
            parts = decoded.split(':')
            user_id = parts[0].to_i
            
            Rails.logger.debug "Decoded token - user_id: #{user_id}, parts: #{parts.length}"
            
            if user_id > 0
              user = User.find_by(id: user_id)
              if user && user.employee?
                if valid_token?(token, user)
                  Rails.logger.debug "Token valid for user: #{user.email}"
                  @current_user = user
                  return
                else
                  Rails.logger.debug "Token invalid for user: #{user.email}"
                end
              else
                Rails.logger.debug "User not found or not employee: #{user_id}"
              end
            end
          rescue => e
            Rails.logger.error "Token decode error: #{e.message}"
            Rails.logger.error e.backtrace.join("\n")
          end
        else
          Rails.logger.debug "No token found in Authorization header"
        end
        
        # Fallback: tentar autenticação por sessão (para web)
        if user_signed_in?
          Rails.logger.debug "Using session authentication for user: #{current_user.email}"
          return
        end
        
        Rails.logger.debug "Authentication failed - returning 401"
        render json: { error: 'Unauthorized' }, status: :unauthorized
      end
      
      def current_user
        @current_user || super
      end
      
      private
      
      def valid_token?(token, user)
        # Token simples: base64(user_id:timestamp:hash)
        # Hash = Digest::SHA256.hexdigest("#{user_id}:#{timestamp}:#{Rails.application.secret_key_base}")
        decoded = Base64.decode64(token)
        parts = decoded.split(':')
        return false if parts.length != 3
        
        user_id = parts[0]
        timestamp = parts[1].to_i
        hash = parts[2]
        
        # Token válido por 30 dias
        return false if Time.now.to_i - timestamp > 30.days.to_i
        
        expected_hash = Digest::SHA256.hexdigest("#{user_id}:#{timestamp}:#{Rails.application.secret_key_base}")
        hash == expected_hash
      end
    end
  end
end

