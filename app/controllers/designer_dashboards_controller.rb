class DesignerDashboardsController < ApplicationController
  before_action :unauthenticated_redirect, :new_designer, :check_legal_entity, :load_designer, :agreement_signed, :load_currency
  before_action :load_pack, only: [:update_pack_form, :remove_pack]

  def main
  end

  def listings
    @packs = @designer.sfx_packs.where.not(id: 100).order(:status)
    @pack_count = {
      all: @packs.count,
      live: @packs.live.count,
      submitted: @packs.submitted.count,
      declined: @packs.declined.count,
      drafts: @packs.draft.count,
      removed: @packs.removed.count
    }
  end

  def sales
    display_currency = current_user.legal_entity.payment_infos.active.last.preferred_currency.upcase
    @sold_items = @designer.sold_items.where(status: 'pending').includes(:sfx_pack).joins(:order).where(order: {status: "paid"}).order(created_at: :desc)
    @past_sold_items = @designer.sold_items.where(status: 'paid').includes(:sfx_pack).joins(:order).where(order: {status: "paid"}).order(created_at: :desc)
    @payout_amount = @sold_items.sum { |payout| payout.payout_amount_cents if payout.status != "paid"} / 100.0
    @currency_symbol = CurrencySymbolService.lookup(@designer.user.legal_entity.payment_infos.last.preferred_currency)
    @start_date = @sold_items.first.order.created_at.to_date.beginning_of_month.to_s if @sold_items.present?
    @end_date = Date.today.to_s
    if params[:filters].present? && params[:filters][:range_date].present?
      @start_date = params[:filters][:range_date].split("to").first.strip
      @end_date = params[:filters][:range_date].split("to").last.strip
      @sold_items = @sold_items.select do |item|
        item.order.created_at.to_date >= @start_date.to_date && item.order.created_at.to_date <= @end_date.to_date
      end
      @past_sold_items = @past_sold_items.select do |item|
        item.order.created_at.to_date >= @start_date.to_date && item.order.created_at.to_date <= @end_date.to_date
      end
    end
  end

  def payouts
    @sold_items = @designer.sold_items.where(status: 'pending').includes(:sfx_pack).joins(:order).where(order: {status: "paid"}).order(created_at: :desc)
    @payout_amount = @sold_items.sum { |payout| payout.payout_amount_cents if payout.status != "paid"} / 100.0
    @payouts = Payout.where(legal_entity: @designer.legal_entity, status: "paid").order(payout_date: :desc)
    @year = Date.today.year
    @currency_symbol = CurrencySymbolService.lookup(@designer.user.legal_entity.payment_infos.last.preferred_currency)
    if @payouts.present?
      @prior_year_payments = @payouts.first.payout_date.year != @payouts.last.payout_date.year
      @first_payout_year = @payouts.last.payout_date.year
      if params[:filters].present? && params[:filters][:year].present?
        @payouts = @payouts.select { |payout| payout.payout_date.year == params[:filters][:year].to_i }
        @year = params[:filters][:year].to_i
      else
        @payouts = @payouts.select { |payout| payout.payout_date.year == Date.today.year }
      end
    end
  end

  def settings
    @legal_entity = current_user.legal_entity
  end

  def help_center
    redirect_to :root_path, notice: "You are not allowed to access this page" unless user_signed_in? && current_user.sound_designer.present?
  end

  def pack_form
    @designer = current_user.sound_designer
    @sfx_pack = SfxPack.new
  end

  def update_pack_form
    @designer = @sfx_pack.sound_designer
    redirect_to designer_listings_path, notice: "You do not have authorisation to access this page" if current_user != @designer.user && !current_user.admin?
  end

  def remove_pack
    @sfx_pack.removed!
    redirect_to designer_listings_path
  end

  def paypal_account
    attributes = payment_params
    @paypal.assign_attributes(attributes)
    if attributes[:preferred_currency].present?
      @paypal.preferred_currency = attributes[:preferred_currency].downcase
    end

    if @paypal.save
      redirect_to designer_main_dashboard_path, notice: "Paypal account updated"
    else
      @legal_entity = current_user.legal_entity
      render :settings, status: :unprocessable_entity
    end
  end

  def update_designer_info
    @designer.update(designer_params)
    @designer.user.save if @designer.user.changed?
    if @designer.save
      redirect_to designer_main_dashboard_path, notice: "Information updated"
    else
      render :main, status: :unprocessable_entity
    end
  end

  def update_designer_bio
    @designer.update(bio_params)
    if @designer.save
      redirect_to designer_main_dashboard_path, notice: "Bio updated"
    else
      render :main, status: :unprocessable_entity
    end
  end

  def update_designer_photo
    @designer.photo.attach(photo_params[:photo])
    if @designer.save(validate: false)
      redirect_to designer_main_dashboard_path, notice: "Photo updated"
    else
      render :main, status: :unprocessable_entity
    end
  end

  def banner
    @designer.banner.attach(params[:sound_designer][:banner])
    if @designer.save(validate: false)
      redirect_to designer_main_dashboard_path, notice: "Banner updated"
    else
      render :main, status: :unprocessable_entity
    end
  end

  private

  def check_legal_entity
    unless current_user.admin?
      if !current_user.legal_entity.present?
        redirect_to new_legal_entity_path
      elsif current_user.legal_entity.incomplete?
        redirect_to edit_legal_entity_path
      elsif !current_user.designer && !current_user.sound_designer.present?
        redirect_to root_path, notice: "You need a seller account to access this page!"
      end
    end
  end

  def load_designer
    if current_user.admin && params[:designer_id].present?
      @designer = SoundDesigner.find(params[:designer_id])
    else
      @designer = current_user.sound_designer
      if @designer.user.legal_entity.nil?
        redirect_to new_legal_entity_path
      else
        @paypal = @designer.user.legal_entity.payment_infos.last || @designer.user.legal_entity.payment_infos.new
      end
    end
  end

  def load_currency
    @preferred_currency = @designer&.user&.legal_entity&.payment_infos&.active&.last&.preferred_currency
  end

  def unauthenticated_redirect
    redirect_to root_path, notice: "You need to sign in to access this page" if !user_signed_in?
  end

  def new_designer
    redirect_to new_sound_designer_path if user_signed_in? && current_user.designer && current_user.sound_designer.nil?
  end

  def load_pack
    @sfx_pack = SfxPack.find(params[:id])
  end

  def payment_params
    params.require(:payment_info).permit(:paypal_account, :preferred_currency)
  end

  def designer_params
    params.require(:sound_designer).permit(:artist_name, :location)
  end

  def bio_params
    params.require(:sound_designer).permit(:bio)
  end

  def photo_params
    params.require(:sound_designer).permit(:photo)
  end

  def agreement_signed
    @agreement_signed = @designer.legal_entity.agreement_acceptances.where(agreement: Agreement.where(active: true)).exists?

    # checking if there is a new agreement that the designer has not signed yet
    @latest_agreement = Agreement.where(active: true).order(created_at: :desc).first
    @is_latest_agreement_signed = @designer.legal_entity.agreement_acceptances.joins(:agreement).where(agreement: { active: true }).pluck(:agreement_id).include?(@latest_agreement&.id) || @designer.legal_entity.agreement_acceptances.empty?

    # this shows the agreement template. we nee to generate the custom agreement for the designer
    @agreement_acceptance = @designer.legal_entity.agreement_acceptances
      .joins(:agreement)
      .where(agreement: { active: true })
      .order(accepted_at: :desc)
      .first
    @agreement = Agreement.find(@agreement_acceptance.agreement_id) if @agreement_acceptance
  end
end
