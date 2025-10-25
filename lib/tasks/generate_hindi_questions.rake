# lib/tasks/generate_hindi_questions.rake
namespace :questions do
  desc "Generate Hindi UPSC questions (runs only if ENABLE_HINDI_QUIZ=true)"
  task generate_hindi: :environment do
    unless ENABLE_HINDI_QUIZ
      puts "⚠️  Skipping Hindi question generation. ENABLE_HINDI_QUIZ is false."
      exit 0
    end

    puts "🌐 Starting Hindi question generation..."

    api_key = ENV['OPENAI_API_KEY']
    if api_key.blank?
      puts "❌ Error: OPENAI_API_KEY missing"
      exit 1
    end

    service         = QuestionGeneratorService.new(api_key)
    target_per_run  = 20
    batch_size      = 2
    topics = [
      "भारतीय राजव्यवस्था और शासन",
      "इतिहास और संस्कृति",
      "भूगोल",
      "अर्थव्यवस्था और सामाजिक विकास",
      "विज्ञान और प्रौद्योगिकी",
      "पर्यावरण और पारिस्थितिकी",
      "समसामयिक घटनाएँ",
      "कला और संस्कृति"
    ]
    paper = "Paper I – General Studies (Hindi)"

    total_saved = 0
    batch_num   = 0

    while total_saved < target_per_run
      batch_num   += 1
      to_request   = [batch_size, target_per_run - total_saved].min
      topic        = topics[(batch_num - 1) % topics.length]

      puts "\n🧩 Batch #{batch_num}: Topic – #{topic}"

      begin
        saved = service.generate_questions(
          count:  to_request,
          paper:  paper,
          topics: [topic]
        )

        # Ensure the language grouping shows up correctly in your UI
        saved.each { |q| q.update!(question_langage_name: "Hindi") }

        puts "✅ Saved #{saved.size} Hindi questions in this batch"
        total_saved += saved.size

      rescue Net::ReadTimeout, Timeout::Error => e
        puts "⏳ Timeout on batch #{batch_num}: #{e.class} #{e.message}. Retrying once..."
        sleep 2
        retry
      rescue => e
        puts "❌ Error in batch #{batch_num}: #{e.message}"
        break
      end

      sleep 1
    end

    puts "\n🎉 Successfully generated #{total_saved} Hindi questions!"
  end
end
