class AddPremiumDatesToUsers < ActiveRecord::Migration[7.2]
  def change
    add_column :users, :premium_started_at, :datetime
    add_column :users, :premium_expires_at, :datetime
  end
end
