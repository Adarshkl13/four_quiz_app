# frozen_string_literal: true

class HomeController < ApplicationController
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

end
