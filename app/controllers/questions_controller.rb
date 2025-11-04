class QuestionsController < ApplicationController
  before_action :authenticate_user!, only: [
    :papers, :start_paper_quiz, :start_paper, :start_daily_quiz,
    :take_quiz, :check_answer, :quiz_results, :end_quiz
  ]
  skip_before_action :verify_authenticity_token, only: [:start_daily_quiz, :check_answer, :end_quiz, :start_paper, :start_paper_quiz]

  # List all imported papers (/questions/papers)
  def papers
    @papers = Question.available_papers
  end

  # Start a quiz for a selected paper (honors free/premium limits)
  def start_paper
    unless current_user.can_start_question_paper?
      flash[:alert] = "Free plan allows #{QP_LIFETIME_LIMIT} Question Paper attempts. Go Premium for unlimited access."
      redirect_to pricing_payments_path and return
    end

    sel_name = params[:question_paper_name] || params[:name]
    sel_year = params[:question_paper_year] || params[:year]
    sel_type = params[:question_paper_type] || params[:type]
    sel_lang = params[:language] || params[:question_langage_name]

    # Randomize ONLY for Top 100 / Top 200 sets (both EN & HI)
    if ["Top 100 Questions", "Top 200 Questions"].include?(sel_type)
      # We store all “Top” questions as type = "Top 200 Questions"; 100 just limits count.
      base_type = "Top 200 Questions"
      limit_n   = sel_type == "Top 100 Questions" ? 100 : 200

      # RANDOM() for Postgres, RAND() for MySQL
      random_fn = ActiveRecord::Base.connection.adapter_name.downcase.include?("mysql") ? "RAND()" : "RANDOM()"

      paper_questions = Question
        .where(question_paper_type: base_type)
        .where(question_langage_name: sel_lang.presence || "English")
        .order(Arel.sql(random_fn))       # <<< only top sets are randomized
        .limit(limit_n)
    else
      # All other imported papers keep their original (stable) order
      scope = Question.from_paper(
        name:     sel_name,
        year:     sel_year,
        type:     sel_type,
        language: sel_lang
      )
      paper_questions = scope.order(:id)
    end

    if paper_questions.blank?
      flash[:error] = "No questions found for the selected paper."
      redirect_to questions_papers_path and return
    end

    ids = paper_questions.ids
    session[:quiz_question_ids] = ids
    session[:quiz_count]        = ids.size
    session[:quiz_started_at]   = Time.current.to_i
    session[:quiz_date]         = Date.current.to_s
    session[:quiz_completed]    = false
    session[:paper_mode]        = true

    current_user.increment_qp_lifetime_attempts!

    flash[:success] = "Question Paper started!"
    redirect_to take_quiz_questions_path(question_index: 0)
  end


  # Backward-compatible endpoint used by your form (maps to start_paper)
  def start_paper_quiz
    params[:question_paper_name] = params[:name]
    params[:question_paper_year] = params[:year]
    params[:question_paper_type] = params[:type]
    start_paper
  end

  # ------------ TAKE QUIZ (shared for daily/paper) ------------
  def take_quiz
    ids = session[:quiz_question_ids]
    if ids.blank?
      flash[:error] = "No active quiz found. Please start a new quiz."
      redirect_to root_path and return
    end

    @mode        = session[:paper_mode] ? 'paper' : 'daily'
    @paper_meta  = session[:paper_mode] ? (session[:paper_meta] || {}) : {}
    @language    = session[:quiz_language].presence || "English"

    @current_question_index = (params[:question_index].presence || 0).to_i
    @total_questions        = ids.size
    @progress               = ((@current_question_index + 1).to_f / @total_questions * 100).round

    qid = ids[@current_question_index]
    @current_question = Question.includes(:options, :correct_option).find_by(id: qid)

    if @current_question.nil?
      flash[:error] = "No more questions available."
      redirect_to root_path and return
    end
  end

  # ------------ CHECK ANSWER (AJAX/JSON) ------------
  def check_answer
    question_id        = params[:question_id].to_i
    selected_option_id = params[:selected_option_id].to_i

    question        = Question.includes(:options, :correct_option).find(question_id)
    selected_option = question.options.find { |opt| opt.id == selected_option_id }
    correct_option  = question.correct_option
    is_correct      = (selected_option_id == correct_option.id)

    user_attempt = current_user.user_attempts.find_or_initialize_by(question_id: question_id)
    user_attempt.chosen_option_id = selected_option_id
    user_attempt.save!

    render json: {
      correct: is_correct,
      correct_option: {
        id: correct_option.id,
        content: correct_option.content,
        letter: option_letter(correct_option, question)
      },
      selected_option: {
        id: selected_option.id,
        content: selected_option.content,
        letter: option_letter(selected_option, question)
      },
      explanation: question.explanation,
      hint: question.hint
    }
  end

  # ------------ END QUIZ & BASIC ANALYTICS ------------
  def end_quiz
    if session[:quiz_count].nil?
      flash[:error] = "No active quiz found to end."
      redirect_to root_path and return
    end

    all_attempts = current_user.user_attempts
                               .includes(:question, :chosen_option)
                               .order(created_at: :desc)

    recent_attempts =
      if all_attempts.empty?
        []
      else
        most_recent_time = all_attempts.first.created_at
        all_attempts.select { |a| a.created_at >= (most_recent_time - 2.hours) }
      end

    correct_answers = recent_attempts.count(&:correct?)
    @score = (correct_answers.to_f / [recent_attempts.count, 1].max * 100).round

    @topic_analytics = {}
    recent_attempts.group_by { |a| a.question.subject }.each do |subject, attempts|
      subject_correct    = attempts.count(&:correct?)
      subject_total      = attempts.count
      subject_percentage = subject_total > 0 ? (subject_correct.to_f / subject_total * 100).round : 0

      @topic_analytics[subject] = {
        correct: subject_correct,
        incorrect: subject_total - subject_correct,
        total: subject_total,
        percentage: subject_percentage
      }
    end

    @quiz_results = {
      score: @score,
      correct_answers: correct_answers,
      total_questions: recent_attempts.count,
      user_attempts: recent_attempts.index_by(&:question_id)
    }

    clear_quiz_session!
    redirect_to latest_attempt_analytics_analytics_path
  end

  # ------------ OPTIONAL RESULTS PAGE ------------
  def quiz_results
    if session[:quiz_count].nil?
      flash[:error] = "No quiz results found."
      redirect_to root_path and return
    end

    today_start = Date.current.beginning_of_day
    today_end   = Date.current.end_of_day
    @questions = Question.includes(:options, :correct_option)
                         .where(created_at: today_start..today_end)
                         .order(:id)

    user_attempts   = current_user.user_attempts
                                  .includes(:chosen_option)
                                  .where(question_id: @questions.map(&:id))
                                  .index_by(&:question_id)
    correct_answers = user_attempts.values.count(&:correct?)
    @score          = (correct_answers.to_f / [session[:quiz_count], 1].max * 100).round

    @topic_analytics = {}
    @questions.group_by(&:subject).each do |subject, subject_questions|
      subject_attempts   = user_attempts.select { |q_id, _| subject_questions.map(&:id).include?(q_id) }
      subject_correct    = subject_attempts.values.count(&:correct?)
      subject_total      = subject_questions.count
      subject_percentage = subject_total > 0 ? (subject_correct.to_f / subject_total * 100).round : 0

      @topic_analytics[subject] = {
        correct: subject_correct,
        incorrect: subject_total - subject_correct,
        total: subject_total,
        percentage: subject_percentage
      }
    end

    @quiz_results = {
      score: @score,
      correct_answers: correct_answers,
      total_questions: session[:quiz_count],
      user_attempts: user_attempts
    }

    session[:quiz_count] = nil
    session[:quiz_date]  = nil
  end

  # ===== DAILY QUIZ (Free: lifetime-limited; Premium: unlimited) =====
  def start_daily_quiz
      unless current_user.can_start_daily_quiz_lifetime?
        flash[:alert] = "You’ve used your free Daily Quiz. Go Premium for unlimited daily quizzes."
        redirect_to pricing_payments_path and return
      end

      # Language selection from params (default English)
      selected_lang = params[:language].presence || "English"
      session[:quiz_language] = selected_lang

      # Look back up to 7 days for selected language
      chosen_date = nil
      questions   = nil

      (0..6).each do |offset|
        d = Date.current - offset
        scope = Question.where(created_at: d.beginning_of_day..d.end_of_day)
                        .where(question_langage_name: selected_lang)
                        .order(:id)
        if scope.exists?
          chosen_date = d
          questions   = scope
          break
        end
      end

      if questions.blank?
        flash[:error] = "No #{selected_lang} daily quiz found for the last 7 days."
        redirect_to root_path and return
      end

      ids = questions.ids
      session[:quiz_question_ids] = ids
      session[:quiz_count]        = ids.size
      session[:quiz_started_at]   = Time.current.to_i
      session[:quiz_date]         = chosen_date.to_s
      session[:quiz_completed]    = false
      session[:paper_mode]        = false

      current_user.increment_daily_quiz_attempts!

      flash[:success] = "Daily quiz (#{selected_lang}) for #{chosen_date.strftime('%B %d, %Y')} started!"
      redirect_to take_quiz_questions_path(question_index: 0)
    rescue => e
      Rails.logger.error "start_daily_quiz error: #{e.class} - #{e.message}"
      flash[:error] = "Unable to start quiz right now."
      redirect_to root_path
    end



  private

  def option_letter(option, question)
    option_index = question.options.order(:id).index(option)
    ('A'..'D').to_a[option_index]
  end

  def clear_quiz_session!
    session[:quiz_question_ids] = nil
    session[:quiz_count]        = nil
    session[:quiz_started_at]   = nil
    session[:quiz_date]         = nil
    session[:paper_mode]        = nil
    session[:quiz_language]     = nil
  end
end
