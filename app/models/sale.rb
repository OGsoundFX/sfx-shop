class Sale < ApplicationRecord
  attr_accessor :designers

  validates :percentage, numericality: {
    only_integer: true,
    greater_than_or_equal_to: 0,
    less_than_or_equal_to: 100
  }

  has_one_attached :banner, service: Rails.env.test? ? :test : :aws_s3_sale_banner_images
  before_destroy :purge_files

  def amount_earned
    Order.where("created_at >= ? AND created_at <= ?", self.start_date, self.end_date).where(status: "paid").sum(&:amount_cents).to_f
  end

  private

  def purge_files
    banner.purge_later
  end
end
