# app/services/question_generator_service.rb
class QuestionGeneratorService
  require 'net/http'
  require 'json'
  require 'uri'
  require 'yaml'

  def initialize(api_key)
    @api_key  = api_key
    @base_url = 'https://api.openai.com/v1/chat/completions'
  end

  def generate_questions(count: 5, paper: 'Paper I – General Studies', topics: [])
    prompt   = build_prompt(count, paper, topics)
    response = call_openai_api(prompt)

    if response['error']
      raise StandardError, "OpenAI API Error: #{response['error']['message']}"
    end

    content = response.dig('choices', 0, 'message', 'content').to_s
    parse_and_save_questions(content, expected_count: count)  # <<< cap & dedupe inside
  end

  private

  def build_prompt(count, paper, topics)
    cfg = load_prompts['upsc_question_generator']
    topics_text = topics.any? ? "Focus on these topics: #{topics.join(', ')}." : ""

    <<~PROMPT.force_encoding('UTF-8')
      #{cfg['system_prompt'].strip}

      Generate EXACTLY #{count} multiple-choice questions for #{paper}.
      #{topics_text}

      #{cfg['requirements'].strip}

      STRICT OUTPUT:
      - Return a single JSON ARRAY of length #{count}.
      - Each element (object) keys:
        question, subject, topic, options (exactly 4 strings), correct_index (0-3),
        hint, explanation, difficulty, source_tag
      - No markdown fences. No extra text before/after JSON.
    PROMPT
  end

  def load_prompts
    prompts = YAML.load_file(Rails.root.join('config', 'prompts.yml'))
    prompts.each do |_, value|
      if value.is_a?(Hash)
        value.each { |k, v| value[k] = v.force_encoding('UTF-8') if v.is_a?(String) }
      end
    end
    prompts
  end

  def call_openai_api(prompt)
    uri = URI(@base_url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_NONE if Rails.env.development?

    http.read_timeout = 60     # tighter
    http.open_timeout = 20

    req = Net::HTTP::Post.new(uri)
    req['Authorization'] = "Bearer #{@api_key}"
    req['Content-Type']  = 'application/json'
    req.body = {
      model: 'gpt-4.1',
      messages: [{ role: 'user', content: prompt }],
      temperature: 0.2,    # more deterministic
      max_tokens: 4000     # avoid huge dumps
    }.to_json

    res = http.request(req)
    if res.code.to_i >= 400
      err = JSON.parse(res.body) rescue { 'error' => { 'message' => "HTTP #{res.code}" } }
      raise StandardError, "API Error: #{err.dig('error', 'message')}"
    end
    JSON.parse(res.body)
  end

  # ---------- CHANGED: cap to expected_count, validate, dedupe ----------
  def parse_and_save_questions(json_content, expected_count:)
    clean = json_content.gsub(/```json|```/i, '').strip

    data =
      begin
        JSON.parse(clean)
      rescue JSON::ParserError
        if (m = clean.match(/\[[\s\S]*\]/))
          JSON.parse(m[0])
        else
          raise StandardError, "Generator returned non-JSON"
        end
      end

    arr =
      if data.is_a?(Array)
        data
      elsif data.is_a?(Hash) && data['questions'].is_a?(Array)
        data['questions']
      else
        raise StandardError, "Unexpected JSON shape from generator"
      end

    Rails.logger.info "[QGen] requested=#{expected_count} returned=#{arr.size}"
    arr = arr.first(expected_count)  # <<< hard cap

    saved = []
    arr.each_with_index do |q, i|
      begin
        next unless valid_question?(q)

        # >>> DEDUPE by exact content
        q_content = q['question'].to_s.strip
        next if q_content.blank? || Question.exists?(content: q_content)

        saved << create_question_from_data(q)
      rescue => e
        Rails.logger.error "Error saving Q#{i+1}: #{e.message}"
      end
    end

    Rails.logger.info "[QGen] saved=#{saved.size} (cap #{expected_count})"
    saved
  end

  def valid_question?(q)
    return false unless q.is_a?(Hash)
    return false if q['question'].to_s.strip.blank?

    opts = Array(q['options']).first(4)
    return false unless opts.size == 4 && opts.all? { |o| o.to_s.strip.present? }

    idx = q['correct_index'].to_i
    idx.between?(0, 3)
  end

  def create_question_from_data(data)
    question = Question.create!(
      content:      data['question'].to_s.force_encoding('UTF-8'),
      subject:      data['subject'].to_s.force_encoding('UTF-8'),
      topic:        data['topic'].to_s.force_encoding('UTF-8'),
      hint:         data['hint'].to_s.force_encoding('UTF-8'),
      explanation:  data['explanation'].to_s.force_encoding('UTF-8'),
      difficulty:   data['difficulty'].to_s.force_encoding('UTF-8'),
      source_tag:   (data['source_tag'].presence || "bulk_#{Date.current}").to_s
    )

    options = []
    Array(data['options']).first(4).each do |opt|
      options << question.options.create!(content: opt.to_s.force_encoding('UTF-8'))
    end

    idx = data['correct_index'].to_i
    raise "Invalid correct_index: #{idx}" unless idx.between?(0, 3)
    question.update!(correct_option: options[idx])

    question
  end
end
