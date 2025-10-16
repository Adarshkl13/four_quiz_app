class PdfImportService
  require "net/http"
  require "json"
  require "uri"

  def initialize(file_path:, openai_api_key:, metadata: {})
    @file_path = file_path
    @api_key   = openai_api_key
    @meta      = (metadata || {}).symbolize_keys
  end

  def process!
    raise "Missing OPENAI_API_KEY" if @api_key.blank?
    Rails.logger.info "[PdfImportService] process! called"

    raw_text = extract_text(@file_path)
    Rails.logger.info "[PdfImportService] extracted text length=#{raw_text.length}"

    # 🔹 Fill any missing metadata from text/filename here
    autofill_missing_metadata_from_text!(raw_text)

    questions = extract_question_blocks(raw_text)
    Rails.logger.info "[PdfImportService] blocks found=#{questions.size}"

    if questions.empty?
      Rails.logger.warn "[PdfImportService] no blocks from primary text; trying OCR re-extract"
      ocr_text = ocr_pdf(@file_path)
      Rails.logger.info "[PdfImportService] OCR text length=#{ocr_text.length}"
      autofill_missing_metadata_from_text!(ocr_text) # try again with OCR text
      questions = extract_question_blocks(ocr_text)
      Rails.logger.info "[PdfImportService] blocks after OCR=#{questions.size}"
    end

    saved = 0
    errors = []
    preview = []

    questions.each_with_index do |block, i|
      next if block.blank? || block.length < 25

      ai_data = call_openai(block)
      next if ai_data["skip"]

      question = save_question(ai_data)
      saved += 1
      preview << question.content if preview.size < 5
      sleep(0.5)
    rescue => e
      errors << { index: i + 1, error: e.message }
      next
    end

    { saved: saved, errors: errors, preview: preview }
  end

  private

  def extract_text(path)
    Rails.logger.info "[PdfImportService] extract_text: trying pdf-reader"
    reader = PDF::Reader.new(path)
    text = reader.pages.map(&:text).join("\n").to_s
    return text unless text.strip.empty? || text.length < 500
    Rails.logger.warn "[PdfImportService] pdf text too short (#{text.length}); falling back to OCR"
    ocr_pdf(path)
  rescue => e
    Rails.logger.warn "[PdfImportService] pdf-reader failed (#{e.message}); OCR fallback"
    ocr_pdf(path)
  end

  def ocr_pdf(path)
    Rails.logger.info "[PdfImportService] OCR start"
    text = ""
    Dir.mktmpdir do |dir|
      system("pdftoppm -png -r 300 '#{path}' #{dir}/page")
      Dir.glob("#{dir}/page*.png").sort.each_with_index do |img, idx|
        Rails.logger.info "[PdfImportService] OCR page #{idx + 1}"
        text << RTesseract.new(img, lang: "hin+eng").to_s << "\n"
      end
    end
    Rails.logger.info "[PdfImportService] OCR done, length=#{text.length}"
    text
  end

  def extract_question_blocks(raw)
    text = raw.to_s
              .gsub("\r", "")
              .gsub(/[ \t]/, " ")
              .gsub(/[ ]{2,}/, " ")
              .gsub(/\n{3,}/, "\n\n")

    blocks = []
    blocks += text.scan(/^\s*(\d{1,3})\.\s*(.+?)(?=^\s*\d{1,3}\.\s|\z)/m).map { |(_, b)| b.strip }
    if blocks.empty?
      blocks += text.scan(/^\s*Q\.?\s*\d{1,3}\s*[:\-]?\s*(.+?)(?=^\s*Q\.?\s*\d{1,3}\s*[:\-]?|\z)/mi).map { |(b)| b.strip }
    end
    if blocks.empty?
      blocks += text.scan(/^\s*(?:\(?\d{1,3}\)?\))\s*(.+?)(?=^\s*\(?\d{1,3}\)?\)\s|\z)/m).map { |(b)| b.strip }
    end

    blocks.map! { |b| b.sub(/(?:\n| )*Ans(?:wer)?\s*[:\-]\s*\(?[A-Da-d]\)?\s*$/i, "").strip }
    blocks = blocks.select { |b| b.length >= 30 }

    Rails.logger.info "[PdfImportService] Found #{blocks.size} question blocks (after normalization)"
    blocks.each_with_index { |b, i| Rails.logger.info "[PdfImportService] Block #{i + 1} size=#{b.size}" }
    blocks
  end

  def call_openai(block)
    uri = URI("https://api.openai.com/v1/chat/completions")
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.read_timeout = 90
    http.open_timeout = 30

    prompt = <<~PROMPT
      Extract UPSC-style MCQ details in JSON only. If the text is not a valid MCQ, respond exactly with {"skip": true}.

      Input text:
      #{block}

      Return strictly one JSON object with these keys:
      {
        "question": "full stem with any data given",
        "subject": "e.g., Indian Polity / Economy / History / Geography / Environment / Science / Current Affairs / CSAT",
        "topic": "concise topic",
        "options": ["A text", "B text", "C text", "D text"],
        "correct_index": 0,
        "hint": "short hint",
        "explanation": "why the correct option is right; why others are wrong (brief)",
        "difficulty": "easy|medium|hard"
      }
    PROMPT

    req = Net::HTTP::Post.new(uri)
    req["Authorization"] = "Bearer #{@api_key}"
    req["Content-Type"] = "application/json"
    req.body = {
      model: "gpt-4.1",
      messages: [{ role: "user", content: prompt }],
      temperature: 0.2
    }.to_json

    Rails.logger.info "[PdfImportService] OpenAI request..."
    res = http.request(req)
    return({ "skip" => true }) unless res.is_a?(Net::HTTPSuccess)

    data = JSON.parse(res.body).dig("choices", 0, "message", "content").to_s
    parsed = parse_json(data)
    parsed || { "skip" => true }
  rescue => e
    Rails.logger.error "[PdfImportService] OpenAI call failed: #{e.message}"
    { "skip" => true }
  end

  def parse_json(text)
    cleaned = text.to_s.gsub(/```json|```/, "").strip
    JSON.parse(cleaned)
  rescue
    if (m = cleaned.match(/\{.*\}/m))
      JSON.parse(m[0]) rescue { "skip" => true }
    else
      { "skip" => true }
    end
  end

  def save_question(ai)
    Question.transaction do
      q = Question.create!(
        content: ai["question"],
        subject: ai["subject"],
        topic: ai["topic"],
        hint: ai["hint"],
        explanation: ai["explanation"],
        difficulty: ai["difficulty"],
        source_tag: @meta[:source_tag],
        question_paper_date: @meta[:question_paper_date],
        question_paper_type: @meta[:question_paper_type],
        question_paper_year: @meta[:question_paper_year],
        question_paper_name: @meta[:question_paper_name],
        question_langage_name: @meta[:question_langage_name]
      )

      opts = (ai["options"] || []).first(4).map { |opt| q.options.create!(content: opt) }
      raise "Need 4 options, got #{opts.size}" if opts.size < 4

      idx = ai["correct_index"].to_i
      raise "correct_index out of range: #{idx}" unless idx.between?(0, opts.size - 1)

      q.update!(correct_option: opts[idx])
      q
    end
  rescue ActiveRecord::RecordInvalid => e
    raise "DB validation failed: #{e.record.class} #{e.record.errors.full_messages.join(', ')}"
  end

  # -----------------------
  # Auto-fill helpers
  # -----------------------
  def autofill_missing_metadata_from_text!(text)
    # Language guess by unicode range
    @meta[:question_langage_name] ||= guess_language(text)

    # Year in text
    if @meta[:question_paper_year].blank?
      if (m = text.match(/\b(19|20)\d{2}\b/))
        @meta[:question_paper_year] = m[0]
      end
    end

    # Date in text
    if @meta[:question_paper_date].blank?
      if (m = text.match(/\b(20\d{2}|19\d{2})[-\/.](0[1-9]|1[0-2])[-\/.](0[1-9]|[12]\d|3[01])\b/))
        @meta[:question_paper_date] = m[0]
      elsif (m = text.match(/\b(0[1-9]|[12]\d|3[01])[-\/.](0[1-9]|1[0-2])[-\/.](20\d{2}|19\d{2})\b/))
        @meta[:question_paper_date] = m[0]
      end
    end

    # Paper type (fallback via filename if needed)
    if @meta[:question_paper_type].blank?
      fn = File.basename(@file_path.to_s)
      @meta[:question_paper_type] =
        if fn.match?(/CSAT|Paper[\s\-_]*II/i) || text.match?(/CSAT|Paper\s*II/i)
          "Prelims – Paper II"
        else
          "Prelims – Paper I"
        end
    end

    # Name and source_tag defaults
    if @meta[:question_paper_name].blank?
      @meta[:question_paper_name] = File.basename(@file_path.to_s, File.extname(@file_path.to_s)).tr("_", " ").strip
    end
    @meta[:source_tag] ||= @meta[:question_paper_name]
  end

  def guess_language(text)
    return "Hindi"   if text.to_s.match?(/\p{Devanagari}/)
    "English"
  end
end
