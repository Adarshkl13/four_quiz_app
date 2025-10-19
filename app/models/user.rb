class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_many :user_attempts, dependent: :destroy
  has_many :attempted_questions, through: :user_attempts, source: :question

  # ---- Daily quiz helpers ----
  DAILY_LIMIT = 50

  def reset_daily_quiz_if_new_day!
    if daily_quiz_date != Date.current
      update!(daily_quiz_date: Date.current, daily_quiz_attempts: 0)
    end
  end

  def increment_daily_attempts!
    reset_daily_quiz_if_new_day!
    update!(daily_quiz_attempts: daily_quiz_attempts.to_i + 1)
  end

  def attempts_left_today
    reset_daily_quiz_if_new_day!
    [DAILY_LIMIT - daily_quiz_attempts.to_i, 0].max
  end
end
