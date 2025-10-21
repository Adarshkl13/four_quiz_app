# lib/tasks/questions.rake
namespace :questions do
  desc "Generate a fixed number of questions in small batches (idempotent-ish with dedupe)"
  task generate_bulk: :environment do
    target_per_run = 40                # <<< generate exactly 100 per run
    batch_size     = 2                   # request per API call
    topics = [
      "Indian Polity and Governance",
      "History and Culture",
      "Geography",
      "Economics and Social Development",
      "Science and Technology",
      "Environment and Ecology",
      "Current Affairs",
      "Art and Culture"
    ]
    papers = ["Paper I – General Studies", "Paper II – CSAT"]

    puts "Starting bulk question generation..."
    puts "Target: #{target_per_run} questions (batch size #{batch_size})"

    api_key = ENV['OPENAI_API_KEY']
    if api_key.blank?
      puts " Error: OPENAI_API_KEY is not configured"
      exit 1
    end

    service = QuestionGeneratorService.new(api_key)

    total_saved = 0
    batch_num   = 0

    while total_saved < target_per_run
      batch_num += 1
      to_request = [batch_size, target_per_run - total_saved].min
      break if to_request <= 0

      current_topic = topics[(batch_num - 1) % topics.length]
      current_paper = papers[(batch_num - 1) % papers.length]

      puts "\n Generating batch #{batch_num} (#{to_request})..."
      puts "Topic: #{current_topic}"
      puts "Paper: #{current_paper}"

      begin
        saved = service.generate_questions(
          count:  to_request,
          paper:  current_paper,
          topics: [current_topic]
        )
        puts "Saved #{saved.size} questions in this batch"
        total_saved += saved.size
      rescue Net::ReadTimeout, Timeout::Error => e
        puts " Timeout on batch #{batch_num}: #{e.class} #{e.message}. Retrying once..."
        sleep 2
        retry
      rescue => e
        puts " Error in batch #{batch_num}: #{e.message}"
        break
      end

      sleep 1
    end

    puts "\n Successfully generated #{total_saved} questions!"

    # Helpful per-run visibility (today only)
    today = Date.current
    puts "\nToday's totals:"
    puts "  Questions created today: #{Question.where('DATE(created_at)=?', today).count}"
    puts "  By subject:"
    Question.where('DATE(created_at)=?', today).group(:subject).count.each { |s,c| puts "   • #{s}: #{c}" }
  end
end
