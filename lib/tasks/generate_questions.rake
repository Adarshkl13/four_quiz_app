namespace :questions do
  desc "Generate and save 400 questions to the database"
  task generate_bulk: :environment do
    puts "Starting bulk question generation..."
    puts "Target: 400 questions"
    
    api_key = ENV['OPENAI_API_KEY']
    
    if api_key.blank?
      puts " Error: OPENAI_API_KEY is not configured in .env file"
      exit 1
    end
    
    service = QuestionGeneratorService.new(api_key)
    total_questions = 0
    batch_size = 20
    total_batches = (400.0 / batch_size).ceil
    
    puts " Will generate #{total_batches} batches of #{batch_size} questions each"
    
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
    
    papers = [
      "Paper I – General Studies",
      "Paper II – CSAT"
    ]
    
    begin
      (1..total_batches).each do |batch_num|
        puts "\n Generating batch #{batch_num}/#{total_batches}..."
        
        current_topic = topics[(batch_num - 1) % topics.length]
        current_paper = papers[(batch_num - 1) % papers.length]
        
        current_batch_size = batch_num == total_batches ? (400 - total_questions) : batch_size
        
        puts "Topic: #{current_topic}"
        puts "Paper: #{current_paper}"
        puts "Questions: #{current_batch_size}"
        
        generated_questions = service.generate_questions(
          count: current_batch_size,
          paper: current_paper,
          topics: [current_topic]
        )
        
        total_questions += generated_questions.count
        puts "Generated #{generated_questions.count} questions"
        puts "Total so far: #{total_questions}/400"
        
        sleep(2) if batch_num < total_batches
      end
      
      puts "\n Successfully generated #{total_questions} questions!"
      puts "Question distribution:"
      
      Question.group(:subject).count.each do |subject, count|
        puts "#{subject}: #{count} questions"
      end
      
      Question.group(:topic).count.each do |topic, count|
        puts "#{topic}: #{count} questions"
      end
      
    rescue => e
      puts "\n Error during generation: #{e.message}"
      puts "Generated #{total_questions} questions before error"
      Rails.logger.error "Bulk question generation error: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
      exit 1
    end
  end
  
  desc "Clear all existing questions (use with caution!)"
  task clear_all: :environment do
    puts "WARNING: This will delete ALL questions from the database!"
    print "Are you sure? Type 'yes' to confirm: "
    
    confirmation = STDIN.gets.chomp
    if confirmation.downcase == 'yes'
      Question.destroy_all
      puts "All questions deleted"
    else
      puts "Operation cancelled"
    end
  end
  
  desc "Show question statistics"
  task stats: :environment do
    total_questions = Question.count
    puts "Question Statistics:"
    puts "Total questions: #{total_questions}"
    
    if total_questions > 0
      puts "\n By Subject:"
      Question.group(:subject).count.each do |subject, count|
        puts "#{subject}: #{count} questions"
      end
      
      puts "\n By Topic:"
      Question.group(:topic).count.each do |topic, count|
        puts "#{topic}: #{count} questions"
      end
      
      puts "\n By Difficulty:"
      Question.group(:difficulty).count.each do |difficulty, count|
        puts "#{difficulty}: #{count} questions"
      end
    end
  end
end
