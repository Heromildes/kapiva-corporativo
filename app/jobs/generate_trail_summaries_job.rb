class GenerateTrailSummariesJob < ApplicationJob
  queue_as :default

  def perform(trail_id, user_id)
    trail = Trail.find(trail_id)
    user = User.find(user_id)
    
    # Coletar todos os tópicos que precisam de explicação (categoria 'explanation')
    explanation_topics = []
    exercise_topics = []
    
    (trail.steps || []).each do |step|
      (step['modules'] || []).each do |module_item|
        (module_item['topics'] || []).each do |topic|
          topic_id = (topic[:id] || topic['id']).to_s
          category = topic[:category] || topic['category']
          
          # Tópicos com categoria 'explanation' e que ainda não têm summary
          if category == 'explanation' && !trail.topic_summaries.exists?(topic_uid: topic_id)
            explanation_topics << {
              topic_uid: topic_id,
              title: topic[:title] || topic['title'],
              topic: topic
            }
          end
          
          # Tópicos com categoria 'exercise' e que ainda não têm exercise
          if category == 'exercise' && !trail.topic_exercises.exists?(topic_uid: topic_id)
            exercise_topics << {
              topic_uid: topic_id,
              title: topic[:title] || topic['title'],
              topic: topic
            }
          end
        end
      end
    end
    
    # Gerar explicação para cada tópico
    explanation_topics.each do |topic_data|
      begin
        service = GenerateTopicSummary.new(
          subject: trail.title,
          content: topic_data[:title],
          size: 'curto',
          observations: '',
          timeout: 90
        )
        
        result = service.call
        
        if result[:success]
          trail.topic_summaries.create!(
            topic_uid: topic_data[:topic_uid],
            subject: trail.title,
            content: topic_data[:title],
            size: 'curto',
            observations: '',
            result: result[:result],
            owner: user
          )
        else
          Rails.logger.error "[GenerateTrailSummariesJob] Erro ao gerar explicação para tópico #{topic_data[:topic_uid]}: #{result[:error]}"
        end
      rescue => e
        Rails.logger.error "[GenerateTrailSummariesJob] Exceção ao gerar explicação para tópico #{topic_data[:topic_uid]}: #{e.message}"
        Rails.logger.error e.backtrace.join("\n")
      end
    end
    
    # Gerar exercícios para cada tópico
    exercise_topics.each do |topic_data|
      begin
        service = GenerateTopicExercise.new(
          subject: trail.title,
          content: topic_data[:title],
          timeout: 90
        )
        
        result = service.call
        
        if result[:success]
          trail.topic_exercises.create!(
            topic_uid: topic_data[:topic_uid],
            subject: trail.title,
            content: topic_data[:title],
            result: result[:result],
            owner: user
          )
        else
          Rails.logger.error "[GenerateTrailSummariesJob] Erro ao gerar exercício para tópico #{topic_data[:topic_uid]}: #{result[:error]}"
        end
      rescue => e
        Rails.logger.error "[GenerateTrailSummariesJob] Exceção ao gerar exercício para tópico #{topic_data[:topic_uid]}: #{e.message}"
        Rails.logger.error e.backtrace.join("\n")
      end
    end
    
    # Marcar a trilha como tendo as explicações e exercícios gerados
    trail.update_column(:summaries_generated_at, Time.current)
  end
end

