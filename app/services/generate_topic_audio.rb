class GenerateTopicAudio
  def initialize(topic_summary:)
    @topic_summary = topic_summary
  end

  def call
    return { success: false, error: "Explicação não encontrada" } unless @topic_summary&.result.present?

    # Extrai o texto de cada explicação individualmente
    explanation_data = extract_explanation_data(@topic_summary.result)
    
    return { success: false, error: "Nenhuma explicação encontrada" } if explanation_data.empty?

    begin
      # Remove áudios antigos se existirem
      @topic_summary.audios.purge if @topic_summary.audios.attached?
      
      # Gera um áudio para cada explicação
      audio_urls = []
      explanation_data.each_with_index do |explanation, index|
        text = explanation[:text]
        next if text.blank?
        
        # Gera o áudio usando a Google Cloud Text-to-Speech API
        audio_data = generate_audio_with_google_tts(text)
        
        if audio_data
          # Salva o áudio no Active Storage
          @topic_summary.audios.attach(
            io: StringIO.new(audio_data),
            filename: "audio_#{@topic_summary.topic_uid}_explanation_#{index}_#{Time.current.to_i}.mp3",
            content_type: 'audio/mpeg'
          )
          
          # Adiciona a URL do áudio
          audio_urls << Rails.application.routes.url_helpers.rails_blob_path(@topic_summary.audios.last, only_path: true)
        else
          Rails.logger.error "[GenerateTopicAudio] Erro ao gerar áudio para explicação #{index}"
          audio_urls << nil
        end
      end
      
      if audio_urls.any?(&:present?)
        { success: true, audio_urls: audio_urls }
      else
        { success: false, error: "Erro ao gerar áudios" }
      end
    rescue => e
      Rails.logger.error "[GenerateTopicAudio] Erro: #{e.class} - #{e.message}"
      Rails.logger.error e.backtrace.first(10).join("\n")
      { success: false, error: "Erro ao gerar áudio: #{e.message}" }
    end
  end

  private

  def extract_explanation_data(result_json)
    explanations = []
    
    # Parse do JSON se for string
    content = result_json.is_a?(String) ? JSON.parse(result_json) : result_json
    
    # Extrai textos das explicações mantendo a ordem
    if content['conteudo'] && content['conteudo'].is_a?(Array)
      content['conteudo'].each do |item|
        if item['tipo'] == 'explicacao' && item['texto'].present?
          # Remove tags HTML para ter apenas o texto
          text = strip_html_tags(item['texto'])
          if text.present?
            explanations << {
              title: item['titulo'],
              text: "#{item['titulo']}\n\n#{text}"
            }
          end
        end
      end
    end
    
    explanations
  end

  def strip_html_tags(html)
    # Remove tags HTML básicas, mantendo apenas o texto
    html.gsub(/<[^>]*>/, ' ')
        .gsub(/&nbsp;/, ' ')
        .gsub(/&amp;/, '&')
        .gsub(/&lt;/, '<')
        .gsub(/&gt;/, '>')
        .gsub(/&quot;/, '"')
        .gsub(/\s+/, ' ')
        .strip
  end

  def generate_audio_with_google_tts(text)
    # Usa a chave específica do Text-to-Speech do Google Cloud
    api_key = ENV.fetch("GOOGLE_TTS_API_KEY") { raise "GOOGLE_TTS_API_KEY não definida! Configure a variável de ambiente com a chave da API do Google Cloud Text-to-Speech." }
    
    # Usa a Google Cloud Text-to-Speech API
    # Limita o texto a 5000 caracteres por requisição (limite da API)
    text_chunks = text.scan(/.{1,5000}/)
    audio_parts = []
    
    text_chunks.each do |chunk|
      response = HTTParty.post(
        "https://texttospeech.googleapis.com/v1/text:synthesize?key=#{api_key}",
        headers: {
          'Content-Type' => 'application/json'
        },
        body: {
          input: {
            text: chunk
          },
          voice: {
            languageCode: 'pt-BR',
            name: 'pt-BR-Neural2-C',
            ssmlGender: 'FEMALE'
          },
          audioConfig: {
            audioEncoding: 'MP3',
            speakingRate: 1.0,
            pitch: 0.0,
            volumeGainDb: 0.0
          }
        }.to_json,
        timeout: 120
      )

      if response.code == 200
        body = JSON.parse(response.body)
        if body['audioContent']
          # Decodifica o base64
          audio_parts << Base64.decode64(body['audioContent'])
        else
          Rails.logger.error "[GenerateTopicAudio] Resposta sem audioContent: #{body}"
          return nil
        end
      else
        Rails.logger.error "[GenerateTopicAudio] Erro na API: #{response.code} - #{response.body}"
        return nil
      end
    end
    
    # Combina todos os chunks de áudio em um único arquivo
    audio_parts.join
  rescue => e
    Rails.logger.error "[GenerateTopicAudio] Erro ao chamar API: #{e.message}"
    Rails.logger.error e.backtrace.first(10).join("\n")
    nil
  end
end

