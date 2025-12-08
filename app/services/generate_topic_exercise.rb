class GenerateTopicExercise < BaseGenerator
  def initialize(subject:, content:, timeout: 90)
    @subject = subject.to_s.strip
    @content = content.to_s.strip
    super(timeout: timeout, temperature: 0.2)
  end

  # Sobrescreve o request_body do BaseGenerator para aumentar o limite de saída
  def request_body(prompt)
    {
      contents: [
        { parts: [ { text: prompt } ] }
      ],
      generationConfig: {
        temperature:      @temperature,
        responseMimeType: "application/json",
        maxOutputTokens:  300000,
      }
    }
  end

  def build_prompt
    <<~PROMPT
      Gere um conjunto de 10 questões de múltipla escolha sobre o seguinte assunto:

      Matéria: "#{@subject}"
      Assunto: "#{@content}"

      Gere um JSON com exatamente estas chaves em lowercase sem acento:
      {
        "titulo": <string, título principal do exercício>,
        "questoes": [
          {
            "pergunta": <string, pergunta sobre o assunto>,
            "opcoes": [<array de 4 strings, opções de resposta>],
            "resposta_correta": <integer, índice da opção correta (0-based)>,
            "explicacao": <string, explicação breve sobre por que a resposta está correta>
          },
          ... (10 questões no total)
        ]
      }

      Regras importantes:
      - Gere exatamente 10 questões
      - Cada questão deve ter 4 opções de resposta
      - As questões devem variar em dificuldade (algumas fáceis, médias e difíceis)
      - As questões devem cobrir diferentes aspectos do assunto
      - Use linguagem clara e objetiva
      - As explicações devem ser educativas e ajudar no aprendizado
      - Dentro das strings JSON, use \\n para quebras de linha; não inclua quebras literais
    PROMPT
  end

  def parse_response(response)
    sanitized = nil
    
    # 1) Extrai o conteúdo bruto do chat
    # O BaseGenerator já faz o parsing e fornece um objeto fake com a estrutura { choices: [ { message: { content: ... } } ] }
    begin
      data = JSON.parse(response.body)
      raw  = data.dig("choices", 0, "message", "content").to_s
    rescue => e
      Rails.logger.error "[GenerateTopicExercise] Erro ao parsear response.body: #{e.message}"
      Rails.logger.error "[GenerateTopicExercise] response.body: #{response.body.inspect}"
      return { success: false, error: "Erro ao processar resposta da API: #{e.message}" }
    end
    
    if raw.blank?
      Rails.logger.error "[GenerateTopicExercise] Resposta vazia da API. response.body: #{response.body.inspect}"
      return { success: false, error: "Resposta vazia da API" }
    end
    
    Rails.logger.info "[GenerateTopicExercise] Raw content recebido (primeiros 200 chars): #{raw[0..200]}"
    
    json_text = clean_chat_response(raw)
    
    if json_text.blank?
      Rails.logger.error "[GenerateTopicExercise] JSON text vazio após clean_chat_response. Raw: #{raw[0..200]}"
      return { success: false, error: "Não foi possível extrair JSON da resposta da API" }
    end

    # 2) Sanitiza quebras de linha/tabulações e remove outros control chars
    sanitized = json_text
      .gsub(/\r\n?/, '\\n')
      .gsub(/\t/, '\\t')
      .gsub(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/, '')
      .strip

    # 3) Tenta reparar JSONs incompletos ou malformados
    sanitized = repair_json(sanitized)
    
    if sanitized.blank?
      Rails.logger.error "[GenerateTopicExercise] JSON vazio após repair_json"
      return { success: false, error: "Não foi possível processar o JSON da resposta" }
    end

    # 4) Parse do JSON sanitizado
    begin
      result_hash = JSON.parse(sanitized)
    rescue JSON::ParserError => e
      Rails.logger.error "[GenerateTopicExercise] Erro ao fazer parse do JSON: #{e.message}"
      Rails.logger.error "[GenerateTopicExercise] JSON recebido (últimos 500 chars): #{sanitized&.last(500) || 'N/A'}"
      
      user_message = if e.message.include?("unexpected token")
        "A resposta da API estava incompleta ou malformada. Por favor, tente gerar os exercícios novamente."
      else
        "Formato de resposta inválido da API. Por favor, tente novamente."
      end
      
      return { success: false, error: user_message }
    end

    # 5) Normaliza chaves (remove acentos e coloca em downcase)
    normalized = result_hash.each_with_object({}) do |(k, v), memo|
      key = k.to_s
                 .unicode_normalize(:nfkd)
                 .gsub(/\p{Mn}/, '')
                 .downcase
      memo[key] = v
    end

    # 6) Verifica presença das keys obrigatórias
    required = %w[titulo questoes]
    missing  = required - normalized.keys
    unless missing.empty?
      raise JSON::ParserError, "Faltam as chaves: #{missing.join(', ')}"
    end

    # 7) Valida estrutura das questões
    unless normalized['questoes'].is_a?(Array)
      raise JSON::ParserError, "O campo 'questoes' deve ser um array"
    end

    # Valida cada questão
    normalized['questoes'].each_with_index do |questao, index|
      unless questao.is_a?(Hash)
        raise JSON::ParserError, "Questão #{index + 1} deve ser um objeto"
      end

      required_keys = %w[pergunta opcoes resposta_correta explicacao]
      missing_keys = required_keys - questao.keys.map { |k| k.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, '').downcase }
      unless missing_keys.empty?
        raise JSON::ParserError, "Questão #{index + 1} falta as chaves: #{missing_keys.join(', ')}"
      end

      # Normaliza as chaves da questão também
      questao_normalized = questao.each_with_object({}) do |(k, v), memo|
        key = k.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, '').downcase
        memo[key] = v
      end

      unless questao_normalized['opcoes'].is_a?(Array) && questao_normalized['opcoes'].size == 4
        raise JSON::ParserError, "Questão #{index + 1} deve ter exatamente 4 opções"
      end

      unless questao_normalized['resposta_correta'].is_a?(Integer) && questao_normalized['resposta_correta'].between?(0, 3)
        raise JSON::ParserError, "Questão #{index + 1} tem resposta_correta inválida"
      end

      # Atualiza a questão normalizada no array
      normalized['questoes'][index] = questao_normalized
    end

    # 8) Verifica se tem exatamente 10 questões
    if normalized['questoes'].size != 10
      raise JSON::ParserError, "Deve ter exatamente 10 questões, mas foram encontradas #{normalized['questoes'].size}"
    end

    # Criar objeto message com informações de tokens (já fornecidas pelo BaseGenerator)
    message = OpenStruct.new(
      input_tokens: response.input_tokens || 0,
      output_tokens: response.output_tokens || 0,
      model_id: response.model_id || "gemini-2.5-flash-lite"
    )
    { success: true, result: normalized, message: message }
  rescue JSON::ParserError => e
    Rails.logger.error "[GenerateTopicExercise] Erro ao parsear JSON: #{e.message}"
    Rails.logger.error "[GenerateTopicExercise] JSON recebido (últimos 500 chars): #{sanitized&.last(500) || 'N/A'}"
    
    user_message = if e.message.include?("unexpected token")
      "A resposta da API estava incompleta ou malformada. Por favor, tente gerar os exercícios novamente."
    else
      "Formato de resposta inválido da API. Por favor, tente novamente."
    end
    
    { success: false, error: user_message }
  rescue => e
    Rails.logger.error "[GenerateTopicExercise] Erro inesperado: #{e.class} - #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    { success: false, error: "Erro ao processar resposta da API. Por favor, tente novamente." }
  end

  private

  def clean_chat_response(raw)
    # Remove markdown code blocks se existirem
    cleaned = raw.strip
    cleaned = cleaned.gsub(/^```json\s*/, '').gsub(/^```\s*/, '').gsub(/\s*```$/, '')
    cleaned = cleaned.gsub(/^```\s*/, '').gsub(/\s*```$/, '')
    cleaned = cleaned.strip
    
    # Tenta extrair JSON de respostas que podem ter texto antes/depois
    json_match = cleaned.match(/\{[\s\S]*\}/)
    if json_match
      cleaned = json_match[0]
    end
    
    # Se não encontrou match mas a string não está vazia e parece ser JSON, retorna ela mesma
    if cleaned.blank? && !raw.blank? && raw.strip.start_with?('{')
      cleaned = raw.strip
    end
    
    cleaned
  end
  
  def repair_json(json_string)
    return json_string if json_string.blank?

    # Remove caracteres extras no final (como '}' solto)
    json_string = json_string.strip
    
    # Remove caracteres extras no final que não fazem parte do JSON válido
    while json_string.end_with?('}}') || json_string.end_with?(']]') || json_string.end_with?('},') || json_string.end_with?('],')
      json_string = json_string[0..-2]
    end
    
    # Conta chaves e colchetes para verificar balanceamento (ignorando dentro de strings)
    open_braces = 0
    close_braces = 0
    open_brackets = 0
    close_brackets = 0
    in_string = false
    escape_next = false
    
    json_string.each_char do |char|
      if escape_next
        escape_next = false
        next
      end
      
      if char == '\\'
        escape_next = true
        next
      end
      
      if char == '"' && !escape_next
        in_string = !in_string
        next
      end
      
      next if in_string
      
      case char
      when '{' then open_braces += 1
      when '}' then close_braces += 1
      when '[' then open_brackets += 1
      when ']' then close_brackets += 1
      end
    end

    # Se há mais chaves de fechamento, remove as extras do final
    if close_braces > open_braces
      diff = close_braces - open_braces
      (1..diff).each do
        last_brace = json_string.rindex('}')
        if last_brace && last_brace > 0
          before_brace = json_string[0...last_brace]
          in_string_count = before_brace.scan(/"/).length
          if in_string_count.even?
            json_string = json_string[0...last_brace] + json_string[(last_brace + 1)..-1]
          else
            break
          end
        else
          break
        end
      end
    end

    # Se há mais colchetes de fechamento, remove as extras do final
    if close_brackets > open_brackets
      diff = close_brackets - open_brackets
      (1..diff).each do
        last_bracket = json_string.rindex(']')
        if last_bracket && last_bracket > 0
          before_bracket = json_string[0...last_bracket]
          in_string_count = before_bracket.scan(/"/).length
          if in_string_count.even?
            json_string = json_string[0...last_bracket] + json_string[(last_bracket + 1)..-1]
          else
            break
          end
        else
          break
        end
      end
    end

    # Se falta fechar chaves/colchetes, adiciona
    if open_braces > close_braces
      diff = open_braces - close_braces
      json_string += '}' * diff
    end

    if open_brackets > close_brackets
      diff = open_brackets - close_brackets
      json_string += ']' * diff
    end

    # Remove vírgulas finais antes de fechar objetos/arrays
    json_string = json_string.gsub(/,\s*([}\]])/, '\1')
    
    # Remove vírgulas duplicadas
    json_string = json_string.gsub(/,\s*,/, ',')

    json_string
  end
end

