class AnalyticsController < ApplicationController
  before_action :authenticate_user!

  def latest_attempt_analytics
    @user_attempts = current_user.user_attempts
                                .includes(:question, :chosen_option)
                                .order(created_at: :desc)

    if @user_attempts.empty?
      flash[:notice] = "No quiz attempts found."
      redirect_to root_path and return
    end

    # -------- Global (all attempts) --------
    @total_attempts   = @user_attempts.count
    @correct_attempts = @user_attempts.to_a.count(&:correct?)  # force to array, avoid AR count ambiguity
    @overall_score    = pct(@correct_attempts, @total_attempts)

    @topic_analytics   = build_breakdown(@user_attempts)  { |ua| ua.question.topic }
    @subject_analytics = build_breakdown(@user_attempts)  { |ua| ua.question.subject }

    # -------- Split by mode --------
    @daily_attempts  = @user_attempts.select { |ua| ua.question.question_paper_name.blank? }
    @paper_attempts  = @user_attempts.select { |ua| ua.question.question_paper_name.present? }

    # ---- Daily quiz grouped per day (each day = one card) ----
    @daily_groups = @daily_attempts.group_by { |ua| ua.created_at.to_date }.sort_by(&:first).reverse.to_h
    @daily_data = {}
    @daily_groups.each do |day, arr|
      @daily_data[day] = {
        stats:  build_stats(arr),
        topics: build_breakdown(arr) { |ua| ua.question.topic }
      }
    end

    # ---- Paper cards (each paper = one card) ----
    @paper_groups = @paper_attempts.group_by do |ua|
      [
        ua.question.question_paper_name,
        ua.question.question_paper_year,
        ua.question.question_paper_type
      ]
    end

    @papers_data = {}
    @paper_groups.each do |key, arr|
      @papers_data[key] = {
        stats:  build_stats(arr),
        topics: build_breakdown(arr) { |ua| ua.question.topic }
      }
    end
  end

  private

  def build_stats(attempts)
    total   = attempts.count
    correct = attempts.to_a.count(&:correct?)
    {
      total: total,
      correct: correct,
      incorrect: total - correct,
      score: pct(correct, total)
    }
  end

  def build_breakdown(attempts)
    grouped = attempts.group_by { |ua| yield(ua).presence || "Uncategorized" }
    grouped.each_with_object({}) do |(key, list), h|
      correct = list.to_a.count(&:correct?)
      total   = list.size
      h[key]  = {
        correct: correct,
        incorrect: total - correct,
        total: total,
        percentage: pct(correct, total)
      }
    end
  end

  def pct(numer, denom)
    denom.to_i > 0 ? ((numer.to_f / denom) * 100).round : 0
  end
end
