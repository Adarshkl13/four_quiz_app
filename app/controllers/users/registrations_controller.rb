# app/controllers/users/registrations_controller.rb
class Users::RegistrationsController < Devise::RegistrationsController
  before_action :configure_permitted_parameters, only: [:update]

  def update
    # Native email/password users → use Devise default behavior
    return super if resource.provider.blank?

    # Google-linked user
    attrs = params.require(:user).permit(:email, :user_name, :password, :password_confirmation, :current_password)
    resource.assign_attributes(attrs.slice(:email, :user_name))

    if resource.encrypted_password.blank?
      # --- FIRST TIME password set (no current password required) ---
      if attrs[:password].present?
        unless attrs[:password] == attrs[:password_confirmation]
          resource.errors.add(:password_confirmation, "doesn't match Password")
          set_minimum_password_length
          return render :edit, status: :unprocessable_entity
        end
        resource.password              = attrs[:password]
        resource.password_confirmation = attrs[:password_confirmation]
      end
      return save_and_redirect(resource)
    else
      # --- ALREADY HAS PASSWORD → require current_password to change it ---
      if attrs[:password].present?
        unless attrs[:current_password].present? && resource.valid_password?(attrs[:current_password])
          resource.errors.add(:current_password, "is incorrect")
          set_minimum_password_length
          return render :edit, status: :unprocessable_entity
        end
        unless attrs[:password] == attrs[:password_confirmation]
          resource.errors.add(:password_confirmation, "doesn't match Password")
          set_minimum_password_length
          return render :edit, status: :unprocessable_entity
        end
        resource.password              = attrs[:password]
        resource.password_confirmation = attrs[:password_confirmation]
      end
      return save_and_redirect(resource)
    end
  end

  protected

  def after_update_path_for(resource)
    signed_in_root_path(resource)
  end

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(
      :account_update,
      keys: [:email, :user_name, :password, :password_confirmation, :current_password]
    )
  end

  private

  def save_and_redirect(user)
    if user.save
      bypass_sign_in(user)
      set_flash_message :notice, :updated if is_flashing_format?
      redirect_to after_update_path_for(user)
    else
      set_minimum_password_length
      render :edit, status: :unprocessable_entity
    end
  end
end
