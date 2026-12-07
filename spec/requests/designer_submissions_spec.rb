require "rails_helper"

RSpec.describe "Designer submissions", type: :request do
  let(:invalid_params) do
    {
      designer_submission: {
        first_name: "a" * 21,
        last_name: "Doe",
        email: "jane@example.com"
      }
    }
  end

  it "renders the form with validation errors for an HTML request" do
    post designer_submissions_path, params: invalid_params

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("First name is too long")
  end

  it "updates the form with validation errors for a Turbo request" do
    post designer_submissions_path,
         params: invalid_params,
         headers: { "Accept" => "text/vnd.turbo-stream.html" }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include('target="designer_submission_form"')
    expect(response.body).to include("First name is too long")
  end
end
