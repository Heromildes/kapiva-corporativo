class GenerateTopicSummary < BaseGenerator
  def initialize(subject:, content:, size:, observations:, timeout: 90)
    @subject      = subject.to_s.strip
    @content      = content.to_s.strip
    @size         = size.to_s.strip
    @observations = observations.to_s.strip
    super(timeout: timeout, temperature: 0.4)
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
      Gere um conteúdo educacional interativo em formato de chatbot com base nas seguintes informações:

      Matéria: "#{@subject}"
      Assunto: "#{@content}"
      #{ "Leve em consideração esses dados: \"#{@observations}\"" if @observations.present? }

      A estrutura deve ser alternada entre EXPLICAÇÕES e EXERCÍCIOS, sempre começando com uma explicação.
      Formato: Explicação → Exercício (1 a 3) → Explicação → Exercício (1 a 3) → ...

      Gere um JSON com exatamente estas chaves em lowercase sem acento:
      {
        "titulo": <string, título principal do conteúdo>,
        "conteudo": [
          {
            "tipo": "explicacao",
            "titulo": <string, título da explicação (ex: "O que são negociação em vendas?")>,
            "texto": <string, conteúdo da explicação formatado em HTML. Use tags HTML para formatação, por exemplo, <code class='bg-gray-100 p-2 rounded text-sm'> para trechos de código e envolva palavras importantes com <span class='text-success'>, etc.>,
            "pontos": [<array de 1 a 3 strings, cada uma sendo um ponto específico que pode ser explorado mais a fundo (ex: ["Técnicas de negociação", "Objeções comuns", "Fechamento de vendas"])>]
          },
          {
            "tipo": "exercicio",
            "pergunta": <string, pergunta sobre o conteúdo da explicação anterior>,
            "opcoes": [<array de 3 a 4 strings, opções de resposta>],
            "resposta_correta": <integer, índice da opção correta (0-based)>,
            "explicacao": <string, explicação breve sobre por que a resposta está correta>
          },
          {
            "tipo": "explicacao",
            "titulo": <string, título da próxima explicação>,
            "texto": <string, conteúdo da explicação formatado em HTML>,
            "pontos": [<array de 1 a 3 strings>]
          },
          {
            "tipo": "exercicio",
            "pergunta": <string, pergunta sobre o conteúdo da explicação anterior>,
            "opcoes": [<array de 3 a 4 strings>],
            "resposta_correta": <integer, índice da opção correta (0-based)>,
            "explicacao": <string, explicação breve sobre por que a resposta está correta>
          },
          ...
        ]
      }

      Regras importantes:
      - Sempre comece com um item do tipo "explicacao"
      - Após cada explicação, adicione 1 a 3 exercícios relacionados ao conteúdo dessa explicação
      - Cada explicação deve ter entre 1 e 3 pontos clicáveis no array "pontos"
      - Os exercícios devem testar o entendimento do conteúdo da explicação anterior
      - Use HTML para formatação no campo "texto" das explicações
      - Dentro das strings JSON, use \\n para quebras de linha e \\t para tabulações; não inclua quebras literais
      - O array "conteudo" deve ter pelo menos 4 itens (2 explicações e 2 exercícios)
      - DISTRIBUA AS RESPOSTAS CORRETAS DE FORMA ALEATÓRIA: varie a posição da resposta correta entre todas as opções disponíveis (0, 1, 2, 3). Não concentre as respostas corretas sempre nas mesmas posições. Cada exercício deve ter a resposta correta em uma posição diferente dos anteriores, garantindo uma distribuição equilibrada entre todas as opções.
      #{ @size == "grande" ? "- Gere um conteúdo extenso com pelo menos 6 explicações e 6 exercícios" : "- Gere um conteúdo objetivo com pelo menos 3 explicações e 3 exercícios" }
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
    required = %w[titulo conteudo]
    missing  = required - normalized.keys
    unless missing.empty?
      raise JSON::ParserError, "Faltam as chaves: #{missing.join(', ')}"
    end

    # 7) Valida estrutura do conteúdo
    unless normalized['conteudo'].is_a?(Array)
      raise JSON::ParserError, "O campo 'conteudo' deve ser um array"
    end

    # Valida cada item do conteúdo
    normalized['conteudo'].each_with_index do |item, index|
      unless item.is_a?(Hash)
        raise JSON::ParserError, "Item #{index} do conteúdo deve ser um objeto"
      end

      unless %w[explicacao exercicio].include?(item['tipo'])
        raise JSON::ParserError, "Item #{index} deve ter tipo 'explicacao' ou 'exercicio'"
      end

      if item['tipo'] == 'explicacao'
        required_explicacao = %w[titulo texto pontos]
        missing_explicacao = required_explicacao - item.keys
        unless missing_explicacao.empty?
          raise JSON::ParserError, "Explicação #{index} falta as chaves: #{missing_explicacao.join(', ')}"
        end
        unless item['pontos'].is_a?(Array) && item['pontos'].length.between?(1, 3)
          raise JSON::ParserError, "Explicação #{index} deve ter entre 1 e 3 pontos"
        end
      elsif item['tipo'] == 'exercicio'
        required_exercicio = %w[pergunta opcoes resposta_correta explicacao]
        missing_exercicio = required_exercicio - item.keys
        unless missing_exercicio.empty?
          raise JSON::ParserError, "Exercício #{index} falta as chaves: #{missing_exercicio.join(', ')}"
        end
        unless item['opcoes'].is_a?(Array) && item['opcoes'].length.between?(3, 4)
          raise JSON::ParserError, "Exercício #{index} deve ter entre 3 e 4 opções"
        end
        unless item['resposta_correta'].is_a?(Integer) && item['resposta_correta'].between?(0, item['opcoes'].length - 1)
          raise JSON::ParserError, "Exercício #{index} tem resposta_correta inválida"
        end
      end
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

