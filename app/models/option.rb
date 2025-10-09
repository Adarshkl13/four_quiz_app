class Option < ApplicationRecord
  belongs_to :question
  has_many :user_attempts, foreign_key: :chosen_option_id

  validates :content, presence: true
end
