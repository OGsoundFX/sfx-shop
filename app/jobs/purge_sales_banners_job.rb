class PurgeSalesBannersJob < ApplicationJob
  queue_as :default

  def perform
    Sale.where("end_date < ?", Date.today.last_week).find_each do |sale|
      sale.banner.purge_later if sale.banner.attached?
    end
  end
end
