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

    raw_text = extract_text(@file_path)
    autofill_missing_metadata_from_text!(raw_text)

    questions = extract_question_blocks(raw_text)
    if questions.empty?
      Rails.logger.warn "[PdfImportService] no blocks, retrying via OCR"
      ocr_text = ocr_pdf(@file_path)
      autofill_missing_metadata_from_text!(ocr_text)
      questions = extract_question_blocks(ocr_text)
    end

    saved, errors, preview = 0, [], []

    questions.each_with_index do |block, i|
      next if block.blank? || block.length < 15

      ai_data = call_openai(block)
      next if ai_data["skip"]

      question = save_question(ai_data)
      saved += 1
      preview << question.content if preview.size < 5
      sleep(0.3)
    rescue => e
      errors << { index: i + 1, error: e.message }
      next
    end

    { saved: saved, errors: errors, preview: preview }
  end

  private

  def extract_text(path)
    reader = PDF::Reader.new(path)
    text = reader.pages.map(&:text).join("\n").to_s
    return text unless text.strip.empty? || text.length < 500
    ocr_pdf(path)
  rescue => e
    Rails.logger.warn "[PdfImportService] pdf-reader failed (#{e.message}); fallback to OCR"
    ocr_pdf(path)
  end

  def ocr_pdf(path)
    text = ""
    Dir.mktmpdir do |dir|
      system("pdftoppm -png -r 300 '#{path}' #{dir}/page")
      Dir.glob("#{dir}/page*.png").sort.each do |img|
        text << RTesseract.new(img, lang: "hin+eng").to_s << "\n"
      end
    end
    text
  end

  # 🔹 works across UPSC, RBI, SBI, SSC, Sanskriti, etc.
  def extract_question_blocks(raw)
    text = raw.to_s
              .gsub("\r", "")
              .gsub(/[ \t]+/, " ")
              .gsub(/[ ]{2,}/, " ")
              .gsub(/\n{3,}/, "\n\n")

    blocks = []

    # 1️⃣ “1.” / “2.” style
    blocks += text.scan(/^\s*(\d{1,3})\.\s*(.+?)(?=^\s*\d{1,3}\.\s|\z)/m).map { |(_, b)| b.strip }

    # 2️⃣ “Q1”, “Q.1”, “Q-1”
    if blocks.empty?
      blocks += text.scan(/^\s*Q\.?\s*\-?\s*\d{1,3}\s*[:\-]?\s*(.+?)(?=^\s*Q\.?\s*\-?\s*\d{1,3}\s*[:\-]?|\z)/mi).map { |(b)| b.strip }
    end

    # 3️⃣ “(1)” / “1)”
    if blocks.empty?
      blocks += text.scan(/^\s*\(?\d{1,3}\)?\)\s*(.+?)(?=^\s*\(?\d{1,3}\)?\)\s|\z)/m).map { |(b)| b.strip }
    end

    # 4️⃣ detect embedded option clusters and split
    blocks = blocks.flat_map do |b|
      b.split(/(?=\n\s*(?:A\.|\(?A\)|A\)|\(a\)|a\))\s.+?\n\s*(?:B\.|\(?B\)|B\)|\(b\)|b\))\s.+?\n\s*(?:C\.|\(?C\)|C\)|\(c\)|c\))\s.+?\n\s*(?:D\.|\(?D\)|D\)|\(d\)|d\))\s)/m)
    end

    # remove tail “Answer: C”
    blocks.map! { |b| b.sub(/(?:\n| )*Ans(?:wer)?\s*[:\-]\s*\(?[A-Da-d]\)?\s*$/i, "").strip }

    blocks = blocks.select { |b| b.length >= 15 }
    Rails.logger.info "[PdfImportService] found #{blocks.size} blocks"
    blocks
  end

  def call_openai(block)
    uri = URI("https://api.openai.com/v1/chat/completions")
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true

    prompt = <<~PROMPT
      Extract multiple-choice question data strictly in JSON.
      Input:
      #{block}

      Return only:
      {
        "question": "...",
        "subject": "Polity/Economy/History/etc",
        "topic": "concise topic",
        "options": ["A...", "B...", "C...", "D..."],
        "correct_index": 0,
        "hint": "...",
        "explanation": "...",
        "difficulty": "easy|medium|hard"
      }
    PROMPT

    req = Net::HTTP::Post.new(uri)
    req["Authorization"] = "Bearer #{@api_key}"
    req["Content-Type"] = "application/json"
    req.body = {
      model: "gpt-4.1",
      messages: [{ role: "user", content: prompt }],
      temperature: 0.0,
      response_format: { type: "json_object" }
    }.to_json

    res = http.request(req)
    return { "skip" => true } unless res.is_a?(Net::HTTPSuccess)

    data = JSON.parse(res.body).dig("choices", 0, "message", "content").to_s
    parse_json(data)
  rescue => e
    Rails.logger.error "[PdfImportService] OpenAI failed: #{e.message}"
    { "skip" => true }
  end

  def parse_json(text)
    cleaned = text.to_s.gsub(/```json|```/i, "").strip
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
      content = ai["question"].to_s

      # Detect per-question language; fallback to file-level meta if needed
      q_lang_name = guess_language(content)
      q_lang_name = @meta[:question_langage_name] if q_lang_name.blank? && @meta[:question_langage_name].present?

      q = Question.create!(
        content:               content,
        subject:               ai["subject"],
        topic:                 ai["topic"],
        hint:                  ai["hint"],
        explanation:           ai["explanation"],
        difficulty:            ai["difficulty"],
        source_tag:            @meta[:source_tag],
        question_paper_date:   @meta[:question_paper_date],
        question_paper_type:   @meta[:question_paper_type],
        question_paper_year:   @meta[:question_paper_year],
        question_paper_name:   @meta[:question_paper_name],
        question_langage_name: q_lang_name
      )

      opts = (ai["options"] || []).first(4).map { |opt| q.options.create!(content: opt) }
      raise "Need 4 options, got #{opts.size}" if opts.size < 4

      idx = ai["correct_index"].to_i
      raise "correct_index out of range: #{idx}" unless idx.between?(0, 3)

      q.update!(correct_option: opts[idx])
      q
    end
  end

  def language_code_for(name)
    { "Hindi" => "hi", "English" => "en" }[name] || "en"
  end

  def autofill_missing_metadata_from_text!(text)
    @meta[:question_langage_name] ||= guess_language(text)
    if @meta[:question_paper_year].blank? && (m = text.match(/\b(19|20)\d{2}\b/))
      @meta[:question_paper_year] = m[0]
    end
    if @meta[:question_paper_type].blank?
      fn = File.basename(@file_path.to_s)
      @meta[:question_paper_type] =
        if fn.match?(/CSAT|Paper[\s\-_]*II/i) || text.match?(/CSAT|Paper\s*II/i)
          "Prelims – Paper II"
        else
          "Prelims – Paper I"
        end
    end
    @meta[:question_paper_name] ||= File.basename(@file_path.to_s, File.extname(@file_path.to_s)).tr("_", " ")
    @meta[:source_tag] ||= @meta[:question_paper_name]
  end

  def guess_language(text)
    return "Hindi" if text.to_s.match?(/\p{Devanagari}/)
    "English"
  end
end