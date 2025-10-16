class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable
  has_many :user_attempts, dependent: :destroy
  has_many :attempted_questions, through: :user_attempts, source: :question

  def reset_daily_quiz_if_new_day!
    if daily_quiz_date != Date.current
      update!(daily_quiz_attempts: 0, daily_quiz_date: Date.current)
    end
  end

  def increment_daily_attempts!
    reset_daily_quiz_if_new_day!
    update!(daily_quiz_attempts: daily_quiz_attempts.to_i + 1,
            daily_quiz_date: Date.current)
  end

  def attempts_left_today(limit: 5)
    reset_daily_quiz_if_new_day!
    [limit - daily_quiz_attempts.to_i, 0].max
  end
end
