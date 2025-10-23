class AddPremiumAndQpAttemptsToUsers < ActiveRecord::Migration[7.2]
  def change
    add_column :users, :is_premium, :boolean, default: false, null: false
    add_column :users, :qp_lifetime_attempts, :integer, default: 0, null: false
  end
end
