# app/controllers/users/sessions_controller.rb
class Users::SessionsController < Devise::SessionsController
  def create
    super do |user|
      # Create a new unique token when user logs in
      user.start_new_session!
      session[:current_session_token] = user.current_session_token
    end
  end

  def destroy
    session.delete(:current_session_token)
    super
  end
end