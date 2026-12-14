class FeaturesController < ApplicationController
  def new
    @feature = Feature.new
  end

  def create
    @feature = Feature.new(feature_params)
    if @feature.save
      redirect_to feature_thank_you_path, notice: 'Feature was successfully created.'
    else
      render :new
    end
  end

  def thank_you
    render layout: false
  end

  private

  def feature_params
    params.require(:feature).permit(:artist_name, :project_name, :release_date, :demo_link, :description, :note_about_sfx, images: [])
  end
end
