class CreateUserAttempts < ActiveRecord::Migration[7.2]
  def change
    create_table :user_attempts do |t|
      t.references :user, null: false, foreign_key: true
      t.references :question, null: false, foreign_key: true
      t.bigint :chosen_option_id, null: false

      t.timestamps
    end

    add_index :user_attempts, [:user_id, :question_id]
    add_foreign_key :user_attempts, :options, column: :chosen_option_id
  end
end
