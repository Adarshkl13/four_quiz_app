# frozen_string_literal: true
class HomeController < ApplicationController
  
  before_action :check_active_session, only: [:index]

  def index
  end

  def about
    # ensure @contact exists for the form and for showing errors if we re-render here
    @contact ||= Contact.new
  end

  # (Optional) stubs if you linked these pages
  def privacy_policy; end
  def terms_of_service; end

  def about_cetzone
    @contact ||= Contact.new
  end
  def privacy_policy_cetzone; end  
  def terms_of_service_cetzone; end

  private

  def check_active_session
    return unless user_signed_in?
    return unless current_user.paid_user? # only for paid users

    unless current_user.session_valid?(session[:current_session_token])
      sign_out current_user
      redirect_to new_user_session_path,
        alert: "Your account was logged in from another device. You’ve been logged out."
    end
  end

end