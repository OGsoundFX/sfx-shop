require 'rails_helper'

RSpec.describe "Features", type: :request do
  describe "GET /new" do
    it "renders the submission form with rich text and multiple image uploads" do
      get new_feature_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Feature Submission Form", "trix-editor", 'type="file"', 'multiple="multiple"')
    end
  end

  describe "GET /thank_you" do
    it "renders a homepage button" do
      get feature_thank_you_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Submission received", 'class="error-action" href="/"')
    end
  end

  describe "GET /index" do
    pending "add some examples (or delete) #{__FILE__}"
  end
end
