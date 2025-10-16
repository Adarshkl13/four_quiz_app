class QuestionGeneratorService
  require 'net/http'
  require 'json'
  require 'uri'
  require 'yaml'

  def initialize(api_key)
    @api_key = api_key
    @base_url = 'https://api.openai.com/v1/chat/completions'
  end

  def generate_questions(count: 5, paper: 'Paper I – General Studies', topics: [])
    prompt = build_prompt(count, paper, topics)

    response = call_openai_api(prompt)

    if response['error']
      raise StandardError, "OpenAI API Error: #{response['error']['message']}"
    end

    content = response['choices'][0]['message']['content']
    parse_and_save_questions(content)
  end

  private

  def build_prompt(count, paper, topics)
    prompts_config = load_prompts['upsc_question_generator']
    
    topics_text = topics.any? ? "Focus on these topics: #{topics.join(', ')}." : ""

    count_str  = count.to_s.force_encoding('UTF-8')
    paper_str  = paper.to_s.force_encoding('UTF-8')
    topics_str = topics_text.to_s.force_encoding('UTF-8')

    prompt = <<~PROMPT
      #{prompts_config['system_prompt'].strip}

      Generate #{count_str} multiple-choice questions for #{paper_str}.
      #{topics_str}

      #{prompts_config['requirements'].strip}

      #{prompts_config['json_format'].strip}
    PROMPT

    prompt.force_encoding('UTF-8')
  end

  def self.available_topics(paper_type = 'general_studies')
    prompts = YAML.load_file(Rails.root.join('config', 'prompts.yml'))
    prompts['upsc_question_generator']['topics'][paper_type] || []
  end

  def self.available_papers
    prompts = YAML.load_file(Rails.root.join('config', 'prompts.yml'))
    prompts['upsc_question_generator']['paper_types']
  end

  def load_prompts
    prompts = YAML.load_file(Rails.root.join('config', 'prompts.yml'))
    prompts.each do |key, value|
      if value.is_a?(Hash)
        value.each do |k, v|
          value[k] = v.force_encoding('UTF-8') if v.is_a?(String)
        end
      end
    end
    prompts
  end

  def call_openai_api(prompt)
    uri = URI(@base_url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_NONE if Rails.env.development?


    http.read_timeout = 120
    http.open_timeout = 30

    request = Net::HTTP::Post.new(uri)
    request['Authorization'] = "Bearer #{@api_key}"
    request['Content-Type'] = 'application/json'

    request.body = {
      model: 'gpt-4.1',
      messages: [
        {
          role: 'user',
          content: prompt
        }
      ],
      temperature: 0.7,
      max_tokens: 30000
    }.to_json

    response = http.request(request)

    if response.code.to_i >= 400
      error_data = JSON.parse(response.body) rescue { 'error' => { 'message' => "HTTP #{response.code}" } }
      raise StandardError, "API Error: #{error_data['error']['message']}"
    end

    JSON.parse(response.body)
  rescue Net::ReadTimeout, Timeout::Error => e
    Rails.logger.error "OpenAI API timeout: #{e.message}"
    raise e
  rescue JSON::ParserError => e
    Rails.logger.error "Invalid JSON response: #{e.message}"
    raise StandardError, "Invalid response from question generator"
  end

  def parse_and_save_questions(json_content)
    clean_json = json_content.gsub(/```json\n?/, '').gsub(/```\n?/, '').strip
    questions_data = JSON.parse(clean_json)

    saved_questions = []

    questions_data.each do |question_data|
      begin
        question = create_question_from_data(question_data)
        saved_questions << question if question
      rescue => e
        Rails.logger.error "Error saving question: #{e.message}"
        Rails.logger.error "Question data: #{question_data}"
      end
    end

    saved_questions
  end

  def create_question_from_data(data)
    question = Question.create!(
      content: data['question'].to_s.force_encoding('UTF-8'),
      subject: data['subject'].to_s.force_encoding('UTF-8'),
      topic: data['topic'].to_s.force_encoding('UTF-8'),
      hint: data['hint'].to_s.force_encoding('UTF-8'),
      explanation: data['explanation'].to_s.force_encoding('UTF-8'),
      difficulty: data['difficulty'].to_s.force_encoding('UTF-8'),
      source_tag: data['source_tag'].to_s.force_encoding('UTF-8')
    )

    options = []
    data['options'].each do |option_content|
      options << question.options.create!(
        content: option_content.to_s.force_encoding('UTF-8')
      )
    end

    correct_index = data['correct_index']
    if correct_index >= 0 && correct_index < options.length
      question.update!(correct_option: options[correct_index])
    else
      raise "Invalid correct_index: #{correct_index}"
    end

    question
  end
end
