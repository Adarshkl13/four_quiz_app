class AddDailyQuizUsedToUsers < ActiveRecord::Migration[7.2]
  def change
    add_column :users, :daily_quiz_used, :boolean
  end
end
