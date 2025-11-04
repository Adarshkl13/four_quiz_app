class Question < ApplicationRecord
  has_many :options, dependent: :destroy
  belongs_to :correct_option, class_name: "Option", optional: true

  has_many :user_attempts, dependent: :destroy
  has_many :users, through: :user_attempts

  # Questions created "today"
  scope :today, -> { where(created_at: Date.current.all_day) }

  # Filter by a paper’s name/year/type
  scope :from_paper, ->(opts = {}) {
    rel = where.not(question_paper_name: [nil, ""])
    rel = rel.where(question_paper_name: opts[:name]) if opts[:name].present?
    rel = rel.where(question_paper_year:  opts[:year]) if opts[:year].present?
    rel = rel.where(question_paper_type:  opts[:type]) if opts[:type].present?
    rel = rel.where(question_langage_name: opts[:language]) if opts[:language].present?
    rel
  }

  scope :top_set, ->(type:, language:) {
  where(question_paper_type: type, question_langage_name: language).order(:id)
}

  # Distinct list for the “Question Papers” page
  def self.available_papers
    select(:question_paper_name, :question_paper_year, :question_paper_type, :question_langage_name)
      .where.not(question_paper_name: nil)
      .distinct
      .order(question_paper_year: :desc, question_paper_name: :asc, question_langage_name: :asc)
  end

  def add_option(content:, correct: false)
    option = options.create!(content: content)
    update!(correct_option: option) if correct
    option
  end
end