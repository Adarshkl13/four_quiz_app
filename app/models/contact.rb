class Contact < ApplicationRecord
  validates :name, presence: true, length: { maximum: 120 }
  validates :email, presence: true,
                    length: { maximum: 255 },
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :message, presence: true, length: { maximum: 5000 }
  validates :phone_number, length: { maximum: 20 }, allow_blank: true
end
