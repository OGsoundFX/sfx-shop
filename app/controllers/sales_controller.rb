class SalesController < ApplicationController
  before_action :check_admin

  def new
    @sale = Sale.new

    @packs = ["All"]
    SfxPack.all.each do |pack|
      @packs << pack.title
    end

    @designers = ["All"]
    SoundDesigner.all.each do |designer|
      @designers << designer.artist_name
    end
  end

  def create
    @sale = Sale.new(sale_params)
    pack_array = []

    if pack_params.include? "All"
      SfxPack.all.each do |pack|
        pack_array << pack.id unless pack.price_cents == 0
      end
    elsif pack_params.present?
      pack_params.each do |pack|
        pack_array << SfxPack.where(title: pack).first.id if pack != ""
      end
    end

    if designer_params.include? "All"
      SoundDesigner.all.each do |designer|
        pack_array << designer.sfx_packs.pluck(:id) unless designer.sfx_packs.empty?
      end
    elsif designer_params.present?
      designer_params.each do |designer|
        pack_array << SoundDesigner.where(artist_name: designer).first.sfx_packs.pluck(:id) if designer != ""
      end
    end

    pack_array.flatten!&.uniq!
    @sale.packs = pack_array
    unless @sale.save
      redirect_to new_sale_path, alert: @sale.errors.full_messages.to_sentence
      return
    end

    redirect_to list_sales_path
  end

  def destroy
    Sale.find(params[:id]).destroy
    redirect_to list_sales_path
  end

  private

  def sale_params
    params.require(:sale).permit(:title, :percentage, :start_date, :end_date, :packs, :designers, :banner)
  end

  def pack_params
    params.require(:sale).permit(:title, :percentage, :start_date, :end_date, :packs)
    params[:sale][:packs]
  end

  def designer_params
    params.require(:sale).permit(:title, :percentage, :start_date, :end_date, :designers)
    params[:sale][:designers]
  end

  def check_admin
    redirect_to root_path, alert: "You are not authorised to visit this page" unless current_user&.admin?
  end
end
