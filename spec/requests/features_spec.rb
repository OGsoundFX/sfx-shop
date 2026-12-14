require 'rails_helper'

RSpec.describe "Features", type: :request do
  describe "GET /new" do
    it "renders the submission form with rich text and multiple image uploads" do
      get new_feature_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Feature Submission Form", "trix-editor", 'type="file"', 'multiple="multiple"', 'data-controller="date-picker-feature"')
    end
  end

  describe "POST /create" do
    it "saves the release date" do
      post features_path, params: {
        feature: {
          artist_name: "Test Artist",
          project_name: "Test Project",
          release_date: "2026-12-20",
          demo_link: "https://youtu.be/example",
          description: "<div>Feature description</div>",
          note_about_sfx: "Sounds created for the project"
        }
      }

      expect(response).to redirect_to(feature_thank_you_path)
      expect(Feature.last.release_date).to eq(Date.new(2026, 12, 20))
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
