# app/controllers/payments_controller.rb
require 'net/http'
require 'uri'
require 'json'
require 'securerandom'

class PaymentsController < ApplicationController
  before_action :authenticate_user!
  skip_before_action :verify_authenticity_token, only: [:callback]

  PLAN_AMOUNT = 44 # INR

  def pricing
    # renders pricing page
  end

  def create
    amount = PLAN_AMOUNT
    order_id = "ORD#{SecureRandom.hex(8)}"
    phone    = current_user.try(:phone) || "9999999999"

    payload = {
      order_id: order_id,
      order_amount: amount.to_f,
      order_currency: "INR",
      customer_details: {
        customer_id: current_user.id.to_s,
        customer_email: current_user.email,
        customer_phone: phone
      },
      order_meta: {
        return_url: "#{callback_url}?order_id=#{order_id}"
      },
      order_note: "UPSC Core Premium"
    }

    uri = URI("#{ENV['CASHFREE_BASE_URL']}/orders")
    req = Net::HTTP::Post.new(uri)
    req['Content-Type'] = 'application/json'
    req['Accept']       = 'application/json'
    req['x-client-id']  = ENV['CASHFREE_APP_ID']
    req['x-client-secret'] = ENV['CASHFREE_SECRET_KEY']
    req['x-api-version']   = ENV.fetch('CASHFREE_API_VERSION', '2023-08-01')
    req.body = payload.to_json

    res  = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
    data = JSON.parse(res.body) rescue {}

    if data["payment_session_id"].present?
      render json: { payment_session_id: data["payment_session_id"] }
    else
      render json: { error: "Failed to create order", details: data }, status: :bad_request
    end
  rescue => e
    render json: { error: e.message }, status: :internal_server_error
  end

  def callback
    # (Optionally verify the order with Cashfree here)

    now   = Time.current
    ends  = 1.year.from_now

    current_user.update!(
      premium_started_at:  now,
      premium_expires_at:  ends,
      is_premium:          true # optional: keep in sync if you still use this
    )

    redirect_to root_path, notice: "Payment successful — Premium activated. Enjoy unlimited quizzes & question papers!"
  end

  private

  def callback_url
    "#{request.base_url}/payments/callback"
  end
end



