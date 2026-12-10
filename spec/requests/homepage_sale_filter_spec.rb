require "rails_helper"

RSpec.describe "Homepage sale filter", type: :request do
  before do
    Annoucement.create!(
      content: "Test announcement",
      start_date: Date.current - 1.day,
      end_date: Date.current + 1.day
    )
  end

  it "marks the On Sale filter as selected during an active sale" do
    Sale.create!(
      title: "Test sale",
      percentage: 25,
      start_date: Date.current,
      end_date: Date.current + 1.day,
      packs: []
    )

    get root_path

    expect(response).to have_http_status(:ok)
    on_sale_link = Nokogiri::HTML(response.body).at_css('a.sfx-pack-filter-pill[href="/sfx_packs"]')
    expect(on_sale_link.text).to eq("On Sale")
    expect(on_sale_link["class"].split).to include("is-selected")
  end

  it "hides the On Sale filter when there are no active sales" do
    get root_path

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).css("a.sfx-pack-filter-pill").map(&:text)).not_to include("On Sale")
  end
end
