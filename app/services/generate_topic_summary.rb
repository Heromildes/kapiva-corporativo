class GenerateTopicSummary < BaseGenerator
  def initialize(subject:, content:, size:, observations:, timeout: 90)
    @subject      = subject.to_s.strip
    @content      = content.to_s.strip
    @size         = size.to_s.strip
    @observations = observations.to_s.strip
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
      Gere uma explicação detalhada dos principais tópicos com base nas seguintes informações:

      Matéria: "#{@subject}"
      Assunto: "#{@content}"
      #{ "Leve em consideração esses dados: \"#{@observations}\"" if @observations.present? }

      A explicação deve ser estruturada no formato JSON, Gere um JSON com exatamente estas três chaves em lowercase sem acento:
      {
        "titulo": <string, título da explicação>,
        "topicos": [
          {
            "titulo": <string, título do tópico>,
            "conteudo": <string, conteúdo do tópico formatado em HTML. Insira tags HTML para formatação, por exemplo, <code class='bg-gray-100 p-2 rounded text-sm'> para trechos de código e envolva palavras importantes com <span class='text-success'>, etc.>
          },
          ...
        ],
        "conclusao": <string, resumo final dos pontos abordados formatado em HTML. A conclusão deve estar apenas aqui, não adicione conclusão nos tópicos.>
      }
      Observe: A resposta deve sempre conter as chaves 'titulo', 'topicos' e 'conclusao'.
      Atenção: dentro das strings JSON, use \\n para quebras de linha e \\t para tabulações; não inclua quebras literais.

      #{ @size == "grande" ? "Nota: Os tópicos podem ser um ou mais, e cada tópico deve conter um título e um conteúdo descritivo. Gere uma explicação grande com pelo menos 1000 palavras utilizando HTML para formatação e destaque de elementos importantes." : "Nota: Os tópicos podem ser um ou mais, e cada tópico deve conter um título e um conteúdo descritivo, utilizando HTML para formatação." }
    PROMPT
  end

  def parse_response(response)
    sanitized = nil
    
    # 1) Extrai o conteúdo bruto do chat
    # O BaseGenerator já faz o parsing e fornece um objeto fake com a estrutura { choices: [ { message: { content: ... } } ] }
    data = JSON.parse(response.body)
    raw  = data.dig("choices", 0, "message", "content").to_s
    
    if raw.blank?
      return { success: false, error: "Resposta vazia da API" }
    end
    
    json_text = clean_chat_response(raw)

    # 2) Sanitiza quebras de linha/tabulações e remove outros control chars
    sanitized = json_text
      .gsub(/\r\n?/, '\\n')                    # CR/LF → "\n"
      .gsub(/\t/, '\\t')                       # tab → "\t"
      .gsub(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/, '')  # outros control chars → ''
      .strip

    # 3) Tenta reparar JSONs incompletos ou malformados
    sanitized = repair_json(sanitized)

    # 4) Parse do JSON sanitizado
    result_hash = JSON.parse(sanitized)

    # 5) Normaliza chaves (remove acentos e coloca em downcase)
    normalized = result_hash.each_with_object({}) do |(k, v), memo|
      key = k.to_s
             .unicode_normalize(:nfkd)
             .gsub(/\p{Mn}/, '')
             .downcase
      memo[key] = v
    end

    # 6) Verifica presença das keys obrigatórias
    required = %w[titulo topicos conclusao]
    missing  = required - normalized.keys
    unless missing.empty?
      raise JSON::ParserError, "Faltam as chaves: #{missing.join(', ')}"
    end

    # Criar objeto message com informações de tokens (já fornecidas pelo BaseGenerator)
    message = OpenStruct.new(
      input_tokens: response.input_tokens || 0,
      output_tokens: response.output_tokens || 0,
      model_id: response.model_id || "gemini-2.5-flash-lite"
    )
    { success: true, result: normalized, message: message }
  rescue JSON::ParserError => e
    Rails.logger.error "[GenerateTopicSummary] Erro ao parsear JSON: #{e.message}"
    Rails.logger.error "[GenerateTopicSummary] JSON recebido (últimos 500 chars): #{sanitized&.last(500) || 'N/A'}"
    
    # Mensagem mais amigável para o usuário
    user_message = if e.message.include?("unexpected token")
      "A resposta da API estava incompleta ou malformada. Por favor, tente gerar o resumo novamente."
    else
      "Formato de resposta inválido da API. Por favor, tente novamente."
    end
    
    { success: false, error: user_message }
  rescue => e
    Rails.logger.error "[GenerateTopicSummary] Erro inesperado: #{e.class} - #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    { success: false, error: "Erro ao processar resposta da API. Por favor, tente novamente." }
  end

  private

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

