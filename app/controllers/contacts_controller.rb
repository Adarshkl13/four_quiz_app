class ContactsController < ApplicationController
  # No `new` action/page — the form lives on Home#about

  def create
    @contact = Contact.new(contact_params)

    if @contact.save
      # Stay on the same page with a success flash
      redirect_to about_path, notice: "Thanks! Your message has been sent. We will contact you back within 5 business days."
    else
      # Re-render the same About page so the form shows errors in place
      # Make sure HomeController#about sets @contact (we already do with ||=)
      flash.now[:alert] = "Please fix the errors below."
      render "home/about", status: :unprocessable_entity
    end
  end

  private

  def contact_params
    params.require(:contact).permit(:name, :email, :phone_number, :message)
  end
end
