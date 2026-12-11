class PagesController < ApplicationController
  def home
    @categories = SfxPack.categories
    @designers = SoundDesigner.all
    @current_sales = Sale.where("start_date <= ? AND end_date >= ?", Date.current, Date.current)
    @has_current_sales = @current_sales.exists?
    @on_sale = @has_current_sales
    # includes makes sure that the sound_designer from separate table and attachment are loaded in the request
    # rather then each attachment and sound_designere loaded separatly on html display (in iteration)
    # sorted by display_order
    # @sfx_packs = SfxPack.where(status: "live").includes(:sound_designer).includes(photos_attachments: :blob).sort_by(&:display_order)
    # random display
    # @sfx_packs = SfxPack.where(status: "live").includes(:sound_designer).includes(photos_attachments: :blob).shuffle

    if @has_current_sales
      pack_list = @current_sales.map { |sale| sale.packs }.flatten.uniq
      @sfx_packs = Kaminari.paginate_array(SfxPack.where(status: "live", id: pack_list).includes(:sound_designer).includes(photos_attachments: :blob).sort_by(&:display_order)).page(params[:page]).per(20)
    else
      @sfx_packs = Kaminari.paginate_array(SfxPack.where(status: "live").includes(:sound_designer).includes(photos_attachments: :blob).sort_by(&:display_order)).page(params[:page]).per(20)
    end

    if Date.today < Annoucement.last.end_date && Date.today >= Annoucement.last.start_date
      @announcement = Annoucement.last
    end

    @current_sales_list = {}
    @current_sales.each do |sale|
      sale.packs.each do |pack_id|
        @current_sales_list[pack_id] = sale.percentage
      end
    end

    if @has_current_sales
      @sale_title = @current_sales.order("percentage desc").first.title
      @sale_percentage = @current_sales.order("percentage desc").first.percentage
    end

    if current_user
      audience_id = ENV['MAILCHIMP_LIST_ID']
      begin
        @status = Gibbon::Request.lists(audience_id).members(current_user.email).retrieve.body["status"]
      rescue
        @status = "Not Subscribed"
      end
    end
  end

  def data_protection
  end

  def subscribe
    email = params[:email][:email]
    if email.match?(/\A[^@\s!"§$%&\/()=?`´,;]{4,}+@[^@\s!"§$%&\/()=?`´,;]+[.][a-z]{2,}/)
      SubscribeToNewsletterNoUserService.new(params[:email][:email]).call
      session[:subscribed] = true
      session[:modal_closed] = true
      redirect_to root_path, notice: "Succesfully subscribed with email address #{email}"
    else
      redirect_to root_path, alert: "Invalid email address #{email}"
    end
  end

  def about
  end

  def eula
  end

  def blog
  end

  def the_quest
  end

  def modal_closed
    session[:modal_closed] = true
    redirect_to root_path
  end
end
