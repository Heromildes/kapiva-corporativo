# app/services/base_generator.rb
require 'ostruct'

class BaseGenerator
  include HTTParty
  base_uri 'https://generativelanguage.googleapis.com'
  class_attribute :api_endpoint, default: '/v1beta/models/gemini-2.5-flash-lite:generateContent'

  def initialize(timeout: 90, temperature: default_temperature)
    @timeout     = timeout
    @temperature = temperature
    @api_key     = ENV.fetch("GEMINI_API_KEY") { raise "GEMINI_API_KEY não definida!" }
  end

  def call
    prompt   = build_prompt
    attempts = 0
    max_attempts = 3
    last_error = nil

    while attempts < max_attempts
      attempts += 1
      
      begin
        response = self.class.post(
          self.class.api_endpoint,
          headers: request_headers,
          body:    request_body(prompt).to_json,
          timeout: @timeout,
          verify:  true
        )

        if response.code == 200
          body      = JSON.parse(response.body)
          generated = body.dig("candidates", 0, "content", "parts", 0, "text")
          
          if generated.blank?
            raise StandardError, "Resposta vazia da API"
          end
          
          # Extrair informações de tokens da resposta do Gemini
          usage_metadata = body.dig("usageMetadata") || {}
          input_tokens = usage_metadata["promptTokenCount"] || 0
          output_tokens = usage_metadata["candidatesTokenCount"] || 0

          fake = OpenStruct.new(
            code: 200,
            body: { choices: [ { message: { content: generated } } ] }.to_json,
            input_tokens: input_tokens,
            output_tokens: output_tokens,
            model_id: "gemini-2.5-flash-lite"
          )
          
          result = parse_response(fake)
          
          # Se o parsing falhou mas ainda temos tentativas, tenta novamente
          if !result[:success] && result[:error]&.include?("Formato de resposta inválido") && attempts < max_attempts
            Rails.logger.warn "[BaseGenerator] Tentativa #{attempts} falhou no parsing, tentando novamente..."
            sleep(1) # Pequeno delay antes de tentar novamente
            next # Continua o loop para tentar novamente
          end
          
          return result
        else
          err = JSON.parse(response.body).dig("error", "message") || "Erro desconhecido"
          last_error = err
          if attempts < max_attempts
            Rails.logger.warn "[BaseGenerator] Erro HTTP na tentativa #{attempts}: #{err}, tentando novamente..."
            sleep(1)
            next
          end
          return { success: false, error: err }
        end

      rescue JSON::ParserError, HTTParty::Error, StandardError => e
        last_error = e.message
        if attempts < max_attempts
          Rails.logger.warn "[BaseGenerator] Erro na tentativa #{attempts}: #{e.message}, tentando novamente..."
          sleep(1)
          next # Continua o loop para tentar novamente
        end
      end
    end

    # Se chegou aqui, esgotou todas as tentativas
    { success: false, error: "Erro na API após #{attempts} tentativas: #{last_error}" }
  end

  private

  def request_headers
    {
      'Content-Type'   => 'application/json',
      'x-goog-api-key' => @api_key
    }
  end

  def request_body(prompt)
    {
      contents: [
        { parts: [ { text: prompt } ] }
      ],
      generationConfig: {
        temperature:      @temperature,
        responseMimeType: "application/json"
      }
    }
  end

  # sobrescrever nas subclasses
  def build_prompt
    raise NotImplementedError, "Implemente build_prompt na subclasse"
  end

  def parse_response(response)
    raise NotImplementedError, "Implemente parse_response na subclasse"
  end

  def self.default_temperature
    0.2
  end

  def default_temperature
    self.class.default_temperature
  end

  def clean_chat_response(chat_response)
    if chat_response.start_with?("```json")
      chat_response.sub(/\A```json\s*/, '').sub(/\s*```$/, '')
    else
      chat_response
    end
  end
end

