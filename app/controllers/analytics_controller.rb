class AnalyticsController < ApplicationController
  before_action :authenticate_user!

  def latest_attempt_analytics
    today_start = Time.zone.now.beginning_of_day

    @user_attempts = current_user.user_attempts
                                  .includes(:question, :chosen_option)
                                  .where('created_at >= ?', today_start)
                                  .order(created_at: :desc)
    
    if @user_attempts.empty?
      flash[:notice] = "No quiz attempts found for today."
      redirect_to root_path and return
    end

    @total_attempts = @user_attempts.count
    @correct_attempts = @user_attempts.count(&:correct?)
    @overall_score = (@correct_attempts.to_f / @total_attempts * 100).round

    @topic_analytics = {}
    @user_attempts.group_by { |attempt| attempt.question.topic }.each do |topic, attempts|
      topic_correct = attempts.count(&:correct?)
      topic_total = attempts.count
      topic_percentage = (topic_correct.to_f / topic_total * 100).round
      
      @topic_analytics[topic] = {
        correct: topic_correct,
        incorrect: topic_total - topic_correct,
        total: topic_total,
        percentage: topic_percentage
      }
    end
  end
end
