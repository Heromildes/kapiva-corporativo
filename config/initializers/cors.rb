# frozen_string_literal: true

Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    # Em desenvolvimento, permitir qualquer origem para facilitar testes com Expo Go
    if Rails.env.development?
      origins '*'
      
      resource '/api/*',
        headers: :any,
        methods: [:get, :post, :put, :patch, :delete, :options, :head],
        credentials: false # Não pode usar credentials com '*'
    else
      # Em produção, especificar origens permitidas
      origins 'https://your-production-domain.com'
      
      resource '/api/*',
        headers: :any,
        methods: [:get, :post, :put, :patch, :delete, :options, :head],
        credentials: true
    end
  end
end

