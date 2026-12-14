class Feature < ApplicationRecord
  has_rich_text :description
  has_many_attached :images, service: :aws_s3_feature_images, dependent: :purge_later

  validates :artist_name, :project_name, :demo_link, :description, :note_about_sfx, presence: true
  validates :demo_link, format: {
    with: /\Ahttps?:\/\/(?:[\w-]+\.)*(?:soundcloud\.com|youtube\.com|youtu\.be)(\/[\w\-\.~:\/\?\#\[\]@!\$&'\(\)\*\+,;=]*)?\z/i,
    message: 'must be a valid SoundCloud or YouTube URL'
  }
end
