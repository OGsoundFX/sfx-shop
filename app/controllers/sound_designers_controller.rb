class SoundDesignersController < ApplicationController
  def show
    @designer = SoundDesigner.find(params[:id])
    @sfx_packs = @designer.sfx_packs.where(status: "live")

    # search features
    if params[:dropdown] && params[:dropdown] != "all"
      @sfx_packs = @sfx_packs.where("title ilike :query OR category ilike :query OR tags ilike :query", query: "%#{params[:dropdown]}%").includes(photos_attachments: :blob).sort_by(&:display_order)
      @category = params[:dropdown]
    end

    if params[:search]
      @sfx_packs = @sfx_packs.where("title ilike :query OR category ilike :query OR tags ilike :query OR description ilike :query", query: "%#{params[:search]}%").includes(photos_attachments: :blob).sort_by(&:display_order)
      @search = params[:search]
    end

    # sales
    current_sales = Sale.where("start_date <= ? AND end_date >= ?", Date.current, Date.current)
    @current_sales_list = {}
    current_sales.each do |sale|
      sale.packs.each do |pack_id|
        @current_sales_list[pack_id] = sale.percentage
      end
    end

    @sfx_packs = Kaminari.paginate_array(@sfx_packs).page(params[:page]).per(20)
    @categories = SfxPack.categories
  end

  def new
    session[:new_designer] = true
    if user_signed_in? && current_user.designer && current_user.sound_designer.nil?
      @sound_designer = SoundDesigner.new
    elsif user_signed_in? && !current_user.designer
      redirect_to new_designer_submission_path
    else
      if !user_signed_in?
        redirect_to new_user_session_path, notice: "You must be logged in to create a Sound Designer profile."
      elsif !current_user.designer
        redirect_to root_path, notice: "You must be approved as a Sound Designer to create a Sound Designer profile. Please contact us if you think this is an error."
      else
        redirect_to designer_main_dashboard_path, notice: "You already have a Sound Designer profile."
      end
    end
  end

  def create
    @sound_designer = SoundDesigner.new(sound_designer_params)
    if @sound_designer.save
      prospect = Prospect.find_by_email(current_user.email)
      prospect.destroy if prospect
      redirect_to designer_listings_path, notice: "Sound Designer profile created successfully."
    else
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "sound_designer_form",
            partial: "sound_designers/sound_designer_form"
          ), status: :unprocessable_entity
        end
        format.html { render :new, status: :unprocessable_entity }
      end
    end
  end

  private

  def sound_designer_params
    params.require(:sound_designer).permit(:artist_name, :location, :bio, :photo).merge(user: current_user)
  end
end
