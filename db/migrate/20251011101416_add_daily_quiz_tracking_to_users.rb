class AddDailyQuizTrackingToUsers < ActiveRecord::Migration[7.2]
  def change
    add_column :users, :daily_quiz_attempts, :integer, default: 0
    add_column :users, :daily_quiz_date, :date
  end
end
