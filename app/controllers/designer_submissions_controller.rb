class DesignerSubmissionsController < ApplicationController
  before_action :find_designer_submission, only: [:show, :update]

  def new
    redirect_to designer_submission_path(current_user.designer_submission.access_token) if user_signed_in? && current_user.designer_submission.present?
    @designer_submission = DesignerSubmission.new
    @designer_submission.submission_links.build
  end

  def create
    @designer_submission = DesignerSubmission.new(designer_submission_params)
    @designer_submission.user = User.find_by_email("olivier@bamsfx.com") if Rails.env.development?
    if @designer_submission.save
      @designer_submission.profile_created!
      AdminMailer.new_designer_submission(@designer_submission).deliver_later
      DesignerMailer.submission_received(@designer_submission).deliver_later
      redirect_to designer_submission_url(access_token: @designer_submission.access_token), notice: "Information successfully submitted"
    else
      render :new, status: :unprocessable_entity
      # respond_to do |format|
      #   format.turbo_stream do
      #     render turbo_stream: turbo_stream.update(
      #       "designer_submission_form",
      #       partial: "designer_submissions/submission_form",
      #       locals: { designer_submission: @designer_submission }
      #     ), status: :unprocessable_entity
      #   end
      #   format.html { render :new, status: :unprocessable_entity }
      # end
    end
  end

  def show
    # redirect_to designer_listings_path if current_user.sound_designer.present?
    @submission_link = SubmissionLink.new
  end

  def update
    @designer_submission.update(designer_submission_params)
    redirect_to designer_submission_path(@designer_submission), notice: "Information successfully submitted"
  end

  def thank_you
    # current_user.send_confirmation_instructions unless current_user.confirmed?
    @designer_submission = DesignerSubmission.find(params[:id])
    @designer_submission.submitted!
  end

  def destroy
    DesignerSubmission.find(params[:id]).destroy
    redirect_to submissions_path
  end

  private

  def designer_submission_params
    params.require(:designer_submission).permit(:email, :first_name, :last_name, :location, :individual_tracks)
  end

  def find_designer_submission
    # @designer_submission = DesignerSubmission.find(params[:id])
    @designer_submission = DesignerSubmission.find_by!(access_token: params[:access_token])
  end
end
