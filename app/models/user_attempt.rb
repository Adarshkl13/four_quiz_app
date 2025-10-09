class UserAttempt < ApplicationRecord
  belongs_to :user
  belongs_to :question
  belongs_to :chosen_option, class_name: "Option"

  def correct?
    question.correct_option_id == chosen_option_id
  end
end
