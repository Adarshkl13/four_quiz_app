class AddCurrentSessionTokenToUsers < ActiveRecord::Migration[7.2]
  def change
    add_column :users, :current_session_token, :string
  end
end
