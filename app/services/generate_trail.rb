# app/services/generate_trail.rb
class GenerateTrail < BaseGenerator
  self.api_endpoint = '/v1beta/models/gemini-2.5-flash:generateContent'
  
  def initialize(subject:, content:, size:, observations:, timeout: 120)
    @subject      = subject.to_s.strip
    @content      = content.to_s.strip
    @size         = size.to_s.strip   # Expects "Curto e objetivo" ou "Grande e contextualizado"
    @observations = observations.to_s.strip
    super(timeout: timeout, temperature: 0.2)
  end

  # Monta o prompt com as informações necessárias para gerar a trilha de estudos.
  def build_prompt
    <<~PROMPT
      Gere uma trilha de estudos completa com base nas informações abaixo:

      Matéria: "#{@subject}"
      Assunto: "#{@content}"
      Tipo de estudo: "#{@size}"
      Informações extras: "#{@observations}"

      A trilha deve estar dividida em passos. Cada passo deve conter:
      - Um nome único (ex: "Fundamentos", "Aplicações Práticas", etc)
      - Uma breve descrição do que será abordado
      - Uma cor (success, primary, secondary ou warning)
      - Um array de módulos, onde cada módulo possui:
         - Um título
         - Um array de tópicos, onde cada tópico possui:
            - Um título
            - Uma categoria (explanation ou exercise)
            - Pontos (número inteiro, default 0)

      Exija que o retorno seja exatamente um objeto JSON com a chave "steps" contendo um array de objetos. Cada objeto representa um passo e deve seguir o formato abaixo:
      {
        "steps": [
          {
            "id": 1,
            "name": "Fundamentos",
            "description": "Descrição do primeiro passo",
            "color": "success",
            "modules": [
              {
                "id": "module_1",
                "title": "Módulo de Introdução",
                "topics": [
                  { "id": "topic_1", "title": "Conceitos básicos", "category": "explanation", "points": 10 },
                  { "id": "topic_2", "title": "Exercícios práticos", "category": "exercise", "points": 15 }
                ]
              }
            ]
          }
        ]
      }

      **Importante:** Não inclua nenhum texto adicional. Retorne apenas o JSON estritamente no formato especificado.
      Gere pelo menos 3 passos e pelo menos 2 módulos por passo. Cada módulo deve ter pelo menos 3 tópicos.
    PROMPT
  end

  # Processa a resposta, extraindo o JSON e validando se a chave "steps" está presente.
  def parse_response(response)
    data = JSON.parse(response.body)
    if response.code == 200
      chat_response = data.dig("choices", 0, "message", "content").to_s.strip

      json_string = chat_response[/\{.*\}/m]
      unless json_string
        raise JSON::ParserError, "Não foi possível extrair o JSON esperado da resposta."
      end

      result = JSON.parse(json_string)
      if result.is_a?(Hash) && result.key?("steps")
        # Criar objeto message com informações de tokens
        message = OpenStruct.new(
          input_tokens: response.input_tokens,
          output_tokens: response.output_tokens,
          model_id: response.model_id
        )
        { success: true, result: result, message: message }
      else
        raise JSON::ParserError, "Formato de resposta inválido. A resposta deve conter a chave 'steps'."
      end
    else
      error_message = data.dig("error", "message") || "Erro desconhecido na API"
      { success: false, error: error_message }
    end
  end
end

