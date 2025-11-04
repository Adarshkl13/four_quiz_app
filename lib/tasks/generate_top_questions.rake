# lib/tasks/generate_top_questions.rake
namespace :questions do
  desc "Generate ENGLISH 'Top/Frequently Asked' questions (uses ENV EN_*_FAQ vars)"
  task generate_top_en: :environment do
    puts "🚀 Starting EN Top/FAQ generation..."

    api_key = ENV["OPENAI_API_KEY"]
    if api_key.blank?
      puts "❌ OPENAI_API_KEY missing"
      exit 1
    end

    target_per_run = ENV["EN_FAQ_TARGET_PER_RUN"].to_i
    batch_size     = ENV["EN_FAQ_BATCH_SIZE"].to_i
    paper          = ENV["EN_FAQ_PAPER"]
    topic_text     = ENV["EN_FAQ_TOPIC"]
    paper_type     = ENV.fetch("EN_FAQ_PAPER_TYPE", "Top 200 Questions")  # <-- define it

    if target_per_run <= 0 || batch_size <= 0
      puts "❌ Invalid EN FAQ config. Check EN_FAQ_TARGET_PER_RUN and EN_FAQ_BATCH_SIZE."
      exit 1
    end

    service     = QuestionGeneratorService.new(api_key)
    total_saved = 0
    batch_num   = 0

    while total_saved < target_per_run
      batch_num  += 1
      to_request  = [batch_size, target_per_run - total_saved].min
      puts "\n🧩 EN Batch #{batch_num} (#{to_request})"

      begin
        saved = service.generate_questions(
          count:  to_request,
          paper:  paper,
          topics: [topic_text]     # keep your single long topic string
        )

        saved.each do |q|
          q.update!(
            question_langage_name: "English",
            question_paper_type:   paper_type
          )
        end

        puts "✅ Saved #{saved.size} EN questions"
        total_saved += saved.size
      rescue Net::ReadTimeout, Timeout::Error => e
        puts "⏳ Timeout: #{e.class} #{e.message}. Retrying..."
        sleep 2
        retry
      rescue => e
        puts "❌ Error: #{e.message}"
        break
      end

      sleep 1
    end

    puts "\n🎉 EN generation complete. Saved: #{total_saved}/#{target_per_run}"
  end

  desc "Generate HINDI 'Top/Frequently Asked' questions (uses ENV HI_*_FAQ vars; gated by ENABLE_HINDI_QUIZ)"
  task generate_top_hi: :environment do
    unless ENABLE_HINDI_QUIZ
      puts "⚠️ Skipping HI generation: ENABLE_HINDI_QUIZ=false"
      exit 0
    end
    puts "🚀 Starting HI Top/FAQ generation..."

    api_key = ENV["OPENAI_API_KEY"]
    if api_key.blank?
      puts "❌ OPENAI_API_KEY missing"
      exit 1
    end

    target_per_run = ENV["HI_FAQ_TARGET_PER_RUN"].to_i
    batch_size     = ENV["HI_FAQ_BATCH_SIZE"].to_i
    paper          = ENV["HI_FAQ_PAPER"]
    topic_text     = ENV["HI_FAQ_TOPIC"]
    paper_type     = ENV.fetch("HI_FAQ_PAPER_TYPE", "Top 200 Questions")  # <-- define it
    
    if target_per_run <= 0 || batch_size <= 0
      puts "❌ Invalid HI FAQ config. Check HI_FAQ_TARGET_PER_RUN and HI_FAQ_BATCH_SIZE."
      exit 1
    end

    service     = QuestionGeneratorService.new(api_key)
    total_saved = 0
    batch_num   = 0

    while total_saved < target_per_run
      batch_num  += 1
      to_request  = [batch_size, target_per_run - total_saved].min
      puts "\n🧩 HI बैच #{batch_num} (#{to_request})"

      begin
        saved = service.generate_questions(
          count:  to_request,
          paper:  paper,
          topics: [topic_text]     # keep your single long topic string (Hindi)
        )

        saved.each do |q|
          q.update!(
            question_langage_name: "Hindi",
            question_paper_type:   paper_type
          )
        end

        puts "✅ #{saved.size} हिन्दी प्रश्न सहेजे गए"
        total_saved += saved.size
      rescue Net::ReadTimeout, Timeout::Error => e
        puts "⏳ Timeout: #{e.class} #{e.message}. पुनः प्रयास..."
        sleep 2
        retry
      rescue => e
        puts "❌ त्रुटि: #{e.message}"
        break
      end

      sleep 1
    end

    puts "\n🎉 HI जनरेशन सम्पन्न. सहेजे गए: #{total_saved}/#{target_per_run}"
  end
end
