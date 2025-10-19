
class QuestionsController < ApplicationController
  before_action :authenticate_user!, only: [:papers, :start_paper_quiz, :start_daily_quiz, :take_quiz, :check_answer, :quiz_results]
  skip_before_action :verify_authenticity_token, only: [:start_daily_quiz, :start_paper_quiz, :check_answer]

  # -------- NEW: List available question papers ----------
  def papers
    @papers = Question.available_papers
  end

  # -------- NEW: Start quiz from a specific paper ----------
  def start_paper_quiz
    name = params[:name]
    year = params[:year]
    type = params[:type]

    paper_questions = Question.from_paper(name: name, year: year, type: type).order(:id)
    if paper_questions.blank?
      flash[:error] = "No questions found for that paper."
      redirect_to root_path and return
    end

    ids = paper_questions.pluck(:id)

    session[:quiz_question_ids] = ids
    session[:quiz_count]        = ids.size
    session[:quiz_started_at]   = Time.current.to_i
    session[:quiz_date]         = Date.current.to_s
    session[:quiz_completed]    = false
    session[:quiz_mode]         = 'paper'
    session[:paper_meta]        = { 'name' => name, 'year' => year, 'type' => type }

    flash[:success] = "Started: #{type} (#{year}) – #{name}"
    redirect_to take_quiz_questions_path(question_index: 0)
  end

  # -------- EXISTING: Daily quiz (kept, plus daily-attempt limit you already added) ----------
  def start_daily_quiz
    begin
      current_user.reset_daily_quiz_if_new_day!
      if current_user.daily_quiz_attempts.to_i >= User::DAILY_LIMIT
        flash[:alert] = "You’ve already taken today’s Daily Quiz #{User::DAILY_LIMIT} times. Please come back tomorrow."
        redirect_to root_path and return
      end

      todays_questions = Question.today.order(:id)
      if todays_questions.blank?
        flash[:error] = "No questions available for today. Please run 'rails questions:generate_bulk' first."
        redirect_to root_path and return
      end

      ids = todays_questions.pluck(:id)

      session[:quiz_question_ids] = ids
      session[:quiz_count]        = ids.size
      session[:quiz_started_at]   = Time.current.to_i
      session[:quiz_date]         = Date.current.to_s
      session[:quiz_completed]    = false
      session[:quiz_mode]         = 'daily'
      session[:paper_meta]        = nil

      current_user.increment_daily_attempts!

      flash[:success] = "Daily quiz started! (Attempt ##{current_user.daily_quiz_attempts}/#{User::DAILY_LIMIT})"
      redirect_to take_quiz_questions_path(question_index: 0)

    rescue => e
      Rails.logger.error "start_daily_quiz error: #{e.class} - #{e.message}"
      flash[:error] = "Unable to start quiz. Please try again later."
      redirect_to root_path
    end
  end

  # -------- Shared “take” for both modes (daily/paper) ----------
  def take_quiz
    ids = session[:quiz_question_ids]
    if ids.blank?
      flash[:error] = "No active quiz found. Please start a new quiz."
      redirect_to root_path and return
    end

    if session[:quiz_date] != Date.current.to_s
      # stale session from previous day
      session[:quiz_question_ids] = nil
      session[:quiz_count]        = nil
      session[:quiz_started_at]   = nil
      session[:quiz_date]         = nil
      session[:paper_meta]        = nil
      session[:quiz_mode]         = nil
      flash[:error] = "This quiz was from a previous day. Please start a new daily quiz."
      redirect_to root_path and return
    end

    @mode                   = session[:quiz_mode] # 'daily' or 'paper'
    @paper_meta             = session[:paper_meta] || {}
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

  # -------- Check answer (unchanged logic) ----------
  def check_answer
    question_id       = params[:question_id].to_i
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
        letter: get_option_letter(correct_option, question)
      },
      selected_option: {
        id: selected_option.id,
        content: selected_option.content,
        letter: get_option_letter(selected_option, question)
      },
      explanation: question.explanation,
      hint: question.hint
    }
  end

  # -------- Your existing end_quiz / quiz_results remain as-is ----------
  def end_quiz
    quiz_count = session[:quiz_count]
    if quiz_count.nil?
      flash[:error] = "No active quiz found to end."
      redirect_to root_path and return
    end

    all_attempts = current_user.user_attempts
                               .includes(:question, :chosen_option)
                               .order(created_at: :desc)

    if all_attempts.empty?
      recent_attempts = []
    else
      most_recent_time = all_attempts.first.created_at
      recent_attempts = all_attempts.select { |attempt| attempt.created_at >= (most_recent_time - 2.hours) }
    end

    correct_answers = recent_attempts.count(&:correct?)
    @score = (correct_answers.to_f / recent_attempts.count * 100).round

    @topic_analytics = {}
    recent_attempts.group_by { |attempt| attempt.question.subject }.each do |subject, attempts|
      subject_correct = attempts.count(&:correct?)
      subject_total = attempts.count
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

    session[:quiz_count]      = nil
    session[:quiz_started_at] = nil
    session[:quiz_date]       = nil

    redirect_to latest_attempt_analytics_analytics_path
  end

  def quiz_results
    quiz_count = session[:quiz_count]
    if quiz_count.nil?
      flash[:error] = "No quiz results found."
      redirect_to root_path and return
    end

    today_start = Date.current.beginning_of_day
    today_end   = Date.current.end_of_day
    @questions = Question.includes(:options, :correct_option)
                         .where(created_at: today_start..today_end)
                         .order(:id)

    user_attempts = current_user.user_attempts
                                .includes(:chosen_option)
                                .where(question_id: @questions.map(&:id))
                                .index_by(&:question_id)

    correct_answers = user_attempts.values.count(&:correct?)
    @score = (correct_answers.to_f / quiz_count * 100).round

    @topic_analytics = {}
    @questions.group_by(&:subject).each do |subject, subject_questions|
      subject_attempts = user_attempts.select { |q_id, _| subject_questions.map(&:id).include?(q_id) }
      subject_correct  = subject_attempts.values.count(&:correct?)
      subject_total    = subject_questions.count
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
      total_questions: quiz_count,
      user_attempts: user_attempts
    }

    session[:quiz_count] = nil
    session[:quiz_date]  = nil
  end

  private

  def get_option_letter(option, question)
    option_index = question.options.order(:id).index(option)
    ('A'..'D').to_a[option_index]
  end
end