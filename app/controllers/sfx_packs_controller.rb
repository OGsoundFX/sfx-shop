class SfxPacksController < ApplicationController
  def show
    @pack = SfxPack.includes(:sound_designer).includes(photos_attachments: :blob).find(params[:id])
    unless @pack.live? || @pack.sound_designer.user == current_user || current_user&.admin?
      redirect_to root_path, alert: "Sorry, you are not allowed to access this page"
    end
    @designer = @pack.sound_designer
    @designer_name = @designer.artist_name
    @average_rating = (@pack.reviews.sum { |review| review.rating } / @pack.reviews.count.to_f).ceil(1) if @pack.reviews.present?
    current_sales = Sale.where("start_date <= ? AND end_date >= ?", Date.current, Date.current)
    current_sales.each do |sale|
      sale.packs.each do |pack_id|
        @discount = sale.percentage if @pack.id == pack_id
      end
    end
  end

  def index
    @categories = SfxPack.categories
    @designers = SoundDesigner.all
    @current_sales = Sale.where("start_date <= ? AND end_date >= ?", Date.current, Date.current)
    @has_current_sales = @current_sales.exists?

    packs = SfxPack.where(status: "live").includes(:sound_designer).includes(photos_attachments: :blob)

    if params[:dropdown] && params[:dropdown] != "all"
      packs = packs.where("title ilike :query OR category ilike :query OR tags ilike :query", query: "%#{params[:dropdown]}%")
      @category = params[:dropdown]
    end

    if params[:search]
      packs = packs.where("title ilike :query OR category ilike :query OR tags ilike :query OR description ilike :query", query: "%#{params[:search]}%")
      @search = params[:search]
    end

    if %w[true false].include?(params[:includes_ai])
      @includes_ai = params[:includes_ai]
      packs = packs.where(includes_ai: @includes_ai == "true")
    end

    if SfxPack.asset_types.key?(params[:asset_type])
      @asset_type = params[:asset_type]
      packs = packs.where(asset_type: @asset_type)
    end

    @on_sale = params[:on_sale] == "1" && @has_current_sales
    @free = params[:free] == "1" && !@on_sale

    if @on_sale
      current_sales = Sale.where("start_date <= ? AND end_date >= ?", Date.current, Date.current)
      packs = packs.select do |pack|
        current_sales.any? { |sale| sale.packs.include?(pack.id) }
      end
    elsif @free
      packs = packs.where(status: "live", price_cents: 0)
    end

    @sfx_packs = Kaminari.paginate_array(packs.sort_by(&:display_order)).page(params[:page]).per(20)

    # annoucements
    if Date.today < Annoucement.last.end_date && Date.today >= Annoucement.last.start_date
      @announcement = Annoucement.last
    end

    # sales
    current_sales = Sale.where("start_date <= ? AND end_date >= ?", Date.current, Date.current)
    @current_sales_list = {}
    current_sales.each do |sale|
      sale.packs.each do |pack_id|
        @current_sales_list[pack_id] = sale.percentage
      end
    end

    if current_sales.count > 0
      @sale_title = current_sales.order("percentage desc").first.title
      @sale_percentage = current_sales.order("percentage desc").first.percentage
    end

    # mailing list subscription
    if current_user
      audience_id = ENV['MAILCHIMP_LIST_ID']
      begin
        @status = Gibbon::Request.lists(audience_id).members(current_user.email).retrieve.body["status"]
      rescue
        @status = "Not Subscribed"
      end
    end
  end

  def create
    @designer = SoundDesigner.find(params[:sound_designer_id])
    @sfx_pack = SfxPack.new(sfx_pack_params)
    @sfx_pack.sound_designer = @designer
    @sfx_pack.display_order = 100

    load_agreement_acceptance

    tags_and_categories

    @sfx_pack.status = "submitted"
    # creating the SKU
    if @designer.sfx_packs.count == 0
      increment = "001"
    else
      sfx_packs = @designer.sfx_packs.where.not(sku: nil)
      increment = (sfx_packs.last.sku[6, 3].to_i + 1).to_s
      case increment.size
      when 1 then incement = "00" + increment
      when 2 then incement = "0" + increment
      end
    end
    @sfx_pack.sku = @designer.artist_name.slice(0, 2).upcase + "PACK" + increment

    # Apply currency
    @sfx_pack.currency = @designer.user.legal_entity.payment_infos.last.preferred_currency.downcase
    if @sfx_pack.save
      AdminMailer.new_pack_submission(@sfx_pack).deliver_later
      redirect_to designer_listings_path
    else
      render_pack_submission_form("designer_dashboards/pack_form")
    end
  end

  def update
    @sfx_pack = SfxPack.find(params[:id])
    @designer = @sfx_pack.sound_designer
    load_agreement_acceptance

    # Applying currency
    @sfx_pack.currency = @designer.user.legal_entity.payment_infos.last.preferred_currency.downcase

    @sfx_pack.assign_attributes(sfx_pack_params)
    @sfx_pack.status = :submitted if @sfx_pack.removed?
    tags_and_categories

    if @sfx_pack.save
      redirect_to designer_listings_path
    else
      render_pack_submission_form("designer_dashboards/update_pack_form")
    end
  end

  def destroy
  end

  private

  def load_agreement_acceptance
    @agreement_acceptance = @designer.legal_entity.agreement_acceptances
      .joins(:agreement)
      .where(agreement: { active: true })
      .order(accepted_at: :desc)
      .first
  end

  def sfx_pack_params
    params.require("sfx_pack").permit(:title, :size_mb, :summary, :description, :rich_description, :photos, :price, :number_of_tracks, :duration, :link, :product_link, :sound_list, :sample_rate, :bit_depth, :accept_conditions, :includes_ai, :asset_type)
  end

  def tags_and_categories
    pack_params = params.require(:sfx_pack)
    @sfx_pack.category = Array(pack_params[:category]).reject(&:blank?).join(", ")
    @sfx_pack.tags = Array(pack_params[:tags]).reject(&:blank?).join(", ")
  end

  def render_pack_submission_form(template)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "pack_submission_form",
          partial: "designer_dashboards/pack_submission_form"
        ), status: :unprocessable_entity
      end
      format.html { render template, status: :unprocessable_entity }
    end
  end
end
