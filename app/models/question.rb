class Question < ApplicationRecord
  has_many :options, dependent: :destroy
  belongs_to :correct_option, class_name: "Option", optional: true

  has_many :user_attempts, dependent: :destroy
  has_many :users, through: :user_attempts

  # ---- NEW SCOPES ----
  scope :today, -> { where(created_at: Date.current.all_day) }

  scope :from_paper, ->(name: nil, year: nil, type: nil) do
    rel = where.not(question_paper_name: nil)
    rel = rel.where(question_paper_name: name) if name.present?
    rel = rel.where(question_paper_year: year) if year.present?
    rel = rel.where(question_paper_type: type) if type.present?
    rel
  end

  # Distinct list of available papers (for the “Question Paper” picker)
  def self.available_papers
    select(:question_paper_name, :question_paper_year, :question_paper_type)
      .where.not(question_paper_name: nil)
      .distinct
      .order(question_paper_year: :desc, question_paper_name: :asc)
  end

  def add_option(content:, correct: false)
    option = options.create!(content: content)
    update!(correct_option: option) if correct
    option
  end
end
