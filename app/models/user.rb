class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_many :user_attempts, dependent: :destroy
  has_many :attempted_questions, through: :user_attempts, source: :question

  # === Daily quiz helpers (you already use these) ===
  def premium?
    is_premium
  end

  # === Daily Quiz (lifetime) ===
  def can_start_daily_quiz_lifetime?
    return true if premium?
    daily_quiz_attempts < DAILY_QUIZ_LIFETIME_LIMIT
  end

  def increment_daily_quiz_attempts!
    return if premium?
    increment!(:daily_quiz_attempts)
  end

  # === Question Papers (lifetime) ===
  def can_start_question_paper?
    return true if premium?
    qp_lifetime_attempts < QP_LIFETIME_LIMIT
  end

  def increment_qp_lifetime_attempts!
    return if premium?
    increment!(:qp_lifetime_attempts)
  end

  def premium_active?
    premium_expires_at.present? && premium_expires_at.future?
  end
  alias_method :premium?, :premium_active?   # so the rest of your code keeps working

  def premium_days_left
    return 0 unless premium_active?
    (premium_expires_at.to_date - Date.current).to_i
  end

  def premium_started_on
    premium_started_at&.to_date
  end

  def premium_expires_on
    premium_expires_at&.to_date
  end

end

