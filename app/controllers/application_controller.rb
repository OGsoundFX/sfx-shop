class ApplicationController < ActionController::Base
  before_action :set_currency
  # Prevent CSRF attacks by raising an exception.
  # For APIs, you may want to use :null_session instead.
  protect_from_forgery with: :exception

  before_action :configure_permitted_parameters, if: :devise_controller?

  def after_sign_in_path_for(resource)
    session[:new_designer] ? new_sound_designer_path : root_path
  end

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up) { |u| u.permit(:name, :email, :password, :username, :location, :subscribe, :password_confirmation) }
    devise_parameter_sanitizer.permit(:account_update) { |u| u.permit(:name, :email, :password, :username, :location, :current_password, :password_confirmation) }
  end

  def set_currency
    if Rails.env.development?
      # for testing locally
      session[:currency] = '€'
      session[:location] = "DE"
      # session[:currency] = '$'
      # session[:location] = "US"
      # session[:currency] = '$'
      # session[:location] = "DK"
    else
      location = Geocoder.search(request.remote_ip).first
      country = location&.country_code&.upcase
      eurozone_countries = %w[AT BE CY EE FI FR DE GR IE IT LV LT LU MT NL PT SK SI ES]
      session[:currency] = eurozone_countries.include?(country) ? '€' : '$'
      session[:location] = country || "DE"
    end
  end
end
