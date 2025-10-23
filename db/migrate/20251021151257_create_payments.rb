class CreatePayments < ActiveRecord::Migration[7.2]
  def change
    create_table :payments do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :amount
      t.string :status
      t.string :order_id
      t.string :payment_id

      t.timestamps
    end
  end
end
