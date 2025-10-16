class Question < ApplicationRecord
  has_many :options, -> { order(:id) }, dependent: :destroy

  belongs_to :correct_option, class_name: "Option", optional: true

  has_many :user_attempts, dependent: :destroy
  has_many :users, through: :user_attempts

  def add_option(content:, correct: false)
    option = options.create!(content: content)
    update!(correct_option: option) if correct
    option
  end
end
