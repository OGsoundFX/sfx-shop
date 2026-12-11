class DeleteGuestUsersJob < ApplicationJob
  queue_as :default

  def perform
    User.where("email LIKE ? AND created_at < ?", "guest%@example.com", Date.today.last_month).destroy_all
  end
end
