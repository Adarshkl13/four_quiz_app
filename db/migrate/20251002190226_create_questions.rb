class CreateQuestions < ActiveRecord::Migration[7.2]
  def change
    create_table :questions do |t|
      t.text :content, null: false
      t.string :subject
      t.string :topic
      t.text :hint
      t.text :explanation
      t.string :difficulty
      t.string :source_tag
      t.bigint :correct_option_id, index: true

      t.timestamps
    end
  end
end
