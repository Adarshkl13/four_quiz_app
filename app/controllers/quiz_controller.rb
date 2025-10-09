class QuizController < ApplicationController
  before_action :authenticate_user!, only: [:start, :submit_answer, :results]
  skip_before_action :verify_authenticity_token, only: [:start]

  def start
    count = params[:count].to_i
    paper = params[:paper] || 'Paper I – General Studies'
    topics = params[:topics]&.split(',')&.map(&:strip) || []
    
    count = [count, 1].max
    count = [count, 20].min
    
    api_key = ENV['OPENAI_API_KEY']
    
    if api_key.blank?
      flash[:error] = "OpenAI API key is not configured."
      redirect_to root_path and return
    end

    begin
      service = QuestionGeneratorService.new(api_key)
      questions = service.generate_questions(
        count: count,
        paper: paper,
        topics: topics
      )
      
      session[:quiz_count] = questions.count
      session[:quiz_started_at] = Time.current.to_i
      
      Rails.logger.info "Quiz started with #{questions.count} questions, redirecting to take quiz"
      redirect_to quiz_take_path
      
    rescue Net::ReadTimeout, Net::TimeoutError => e
      flash[:error] = "The quiz generation is taking longer than expected. Please try again with fewer questions."
      Rails.logger.error "Quiz generation timeout: #{e.message}"
      redirect_to root_path
    rescue StandardError => e
      flash[:error] = "Unable to generate quiz at the moment. Please try again later."
      Rails.logger.error "Quiz generation error: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
      redirect_to root_path
    end
  end

  def take
    Rails.logger.info "Take action called with quiz_count: #{session[:quiz_count]}"
    
    quiz_count = session[:quiz_count]
    
    if quiz_count.nil?
      Rails.logger.error "No quiz_count in session, redirecting to root"
      flash[:error] = "No active quiz found. Please start a new quiz."
      redirect_to root_path and return
    end
    
    @current_question_index = params[:question_index].to_i || 0
    
    @questions = Question.includes(:options, :correct_option)
                        .order(created_at: :desc)
                        .limit(quiz_count)
    
    @current_question = @questions[@current_question_index]
    @total_questions = quiz_count
    @progress = ((@current_question_index + 1).to_f / @total_questions * 100).round
    
    if @current_question.nil?
      Rails.logger.error "No current question found"
      flash[:error] = "No more questions available."
      redirect_to root_path and return
    end
    
    Rails.logger.info "Rendering take view with question #{@current_question_index + 1}"
  end

  def submit_answer
    quiz_count = session[:quiz_count]
    
    if quiz_count.nil?
      flash[:error] = "No active quiz found."
      redirect_to root_path and return
    end
    
    question_id = params[:question_id].to_i
    selected_option_id = params[:selected_option_id].to_i
    
    user_attempt = current_user.user_attempts.find_or_initialize_by(question_id: question_id)
    user_attempt.chosen_option_id = selected_option_id
    user_attempt.save!
    
    @current_question_index = params[:question_index].to_i || 0
    next_index = @current_question_index + 1
    
    if next_index < quiz_count
      redirect_to quiz_take_path(question_index: next_index)
    else
      redirect_to quiz_results_path
    end
  end

  def results
    quiz_count = session[:quiz_count]
    
    if quiz_count.nil?
      flash[:error] = "No quiz results found."
      redirect_to root_path and return
    end
    
    @questions = Question.includes(:options, :correct_option)
                        .order(created_at: :desc)
                        .limit(quiz_count)
    
    question_ids = @questions.map(&:id)
    user_attempts = current_user.user_attempts
                                .includes(:chosen_option)
                                .where(question_id: question_ids)
                                .index_by(&:question_id)
    
    correct_answers = user_attempts.values.count(&:correct?)
    @score = (correct_answers.to_f / quiz_count * 100).round
    
    @grade = case @score
    when 90..100 then 'A+'
    when 80..89 then 'A'
    when 70..79 then 'B+'
    when 60..69 then 'B'
    when 50..59 then 'C'
    else 'F'
    end
    
    @quiz_results = {
      score: @score,
      correct_answers: correct_answers,
      total_questions: quiz_count,
      user_attempts: user_attempts
    }
    
    session[:quiz_count] = nil
  end

  private

  def quiz_params
    params.permit(:count, :paper, :topics, :question_id, :selected_option_id, :question_index)
  end
end
