class PdfsController < ApplicationController
  before_action :authenticate_user!, only: [:new, :create]

  def new; end

  def create
    return redirect_to new_pdf_path, alert: "Please upload a PDF." unless params[:pdf_file].present?

    uploaded_file = params[:pdf_file]
    path = Rails.root.join("tmp", "uploads", "#{Time.now.to_i}_#{uploaded_file.original_filename}")
    FileUtils.mkdir_p(File.dirname(path))
    File.open(path, "wb") { |f| f.write(uploaded_file.read) }

    # Start with whatever the user provided (can be blank)
    metadata = {
      source_tag:            params[:source_tag].presence,
      question_paper_date:   params[:question_paper_date].presence,
      question_paper_type:   params[:question_paper_type].presence,
      question_paper_year:   params[:question_paper_year].presence,
      question_paper_name:   params[:question_paper_name].presence,
      question_langage_name: params[:question_langage_name].presence
    }

    # If blanks, try to infer from filename
    autofill_metadata_from_filename!(metadata, uploaded_file.original_filename)

    service = PdfImportService.new(
      file_path: path,
      openai_api_key: ENV["OPENAI_API_KEY"],
      metadata: metadata
    )

    Rails.logger.info "[PDFS] starting import for #{uploaded_file.original_filename}"
    @result = service.process!
    Rails.logger.info "[PDFS] import result: #{@result.inspect}"

    render :show
  rescue => e
    Rails.logger.error("[PdfsController] Import failed: #{e.message}\n#{e.backtrace.join("\n")}")
    redirect_to new_pdf_path, alert: "Import failed: #{e.message}"
  end

  def show
    redirect_to new_pdf_path
  end

  private

  def autofill_metadata_from_filename!(meta, filename)
    base = File.basename(filename.to_s, File.extname(filename.to_s)).tr("_", " ").strip

    # Only set if still blank
    meta[:question_paper_name] ||= base

    # Year (first 19xx/20xx found)
    if meta[:question_paper_year].blank?
      if (m = base.match(/(19|20)\d{2}/))
        meta[:question_paper_year] = m[0]
      end
    end

    # Date YYYY-MM-DD or DD-MM-YYYY or DD/MM/YYYY (keep as string)
    if meta[:question_paper_date].blank?
      if (m = base.match(/\b(20\d{2}|19\d{2})[-\/.](0[1-9]|1[0-2])[-\/.](0[1-9]|[12]\d|3[01])\b/))
        meta[:question_paper_date] = m[0]
      elsif (m = base.match(/\b(0[1-9]|[12]\d|3[01])[-\/.](0[1-9]|1[0-2])[-\/.](20\d{2}|19\d{2})\b/))
        meta[:question_paper_date] = m[0]
      end
    end

    # Paper Type
    if meta[:question_paper_type].blank?
      meta[:question_paper_type] =
        if base.match?(/CSAT|Paper[\s\-_]*II/i)
          "Prelims – Paper II"
        else
          "Prelims – Paper I"
        end
    end

    # Source tag defaults to the name if blank
    meta[:source_tag] ||= meta[:question_paper_name]
  end
end
