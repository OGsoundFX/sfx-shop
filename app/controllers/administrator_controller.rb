class AdministratorController < ApplicationController
  before_action :check_admin

  # main tab
  def admin
    # removing test orders from admin user bamsfx@ogsoundfx.com (Use with id 6)
    orders = Order.joins(:user).where.not(user: { email: "olivier@bamsfx.com"})

    # total orders
    @total_orders_count = orders.where(status: "paid").count
    @total_orders_amount = orders.where(status: "paid").sum(&:amount_cents) / 100

    # current month oders
    @month_orders_count = orders.where(created_at: Time.current.beginning_of_month..Time.current.end_of_month, status: "paid").count
    @month_orders_amount = orders.where(created_at: Time.current.beginning_of_month..Time.current.end_of_month, status: "paid").sum(&:amount_cents) / 100

    # compared to previsous mont
    @delta_count = @month_orders_count - orders.where(created_at: Time.current.last_month.beginning_of_month..Time.current.last_month.end_of_month, status: "paid").count
    @delta_amount = @month_orders_amount - orders.where(created_at: Time.current.last_month.beginning_of_month..Time.current.last_month.end_of_month, status: "paid").sum(&:amount_cents) / 100
    # last 10 orders
    @orders = orders.where(status: "paid").last(10).reverse
  end

  def designer_submissions
    @tab = 'applications'
    @submissions = DesignerSubmission.where(completed: false).order(created_at: :desc).order(:status)
  end

  def designer_legal_entities
    @tab = 'legal_entities'
    @legal_entities = LegalEntity.where.not(status: "accepted").includes(:sound_designer, :user).order(:status).order(created_at: :desc)
  end

  def designers_list
    @designers = SoundDesigner.joins(:user, :legal_entity).where(legal_entity: {status: "accepted"}).where(rejected: false)
  end

  def designers_offline_list
    @designers = SoundDesigner.joins(:user).left_joins(:legal_entity).where.not(legal_entity: {status: "accepted"}).or(SoundDesigner.left_joins(:legal_entity).where(legal_entity: { id: nil })).where.not(rejected: true)
  end

  def designers_rejected_list
    @designers = SoundDesigner.where(rejected: true)
  end

  def designer_packs
    @designer = SoundDesigner.includes(:sfx_packs).find(params[:id])
    @packs = @designer.sfx_packs.where.not(id: 100)
    @pack_count = {
      all: @packs.count,
      live: @packs.live.count,
      submitted: @packs.submitted.count,
      declined: @packs.declined.count,
      drafts: @packs.draft.count,
      removed: @packs.removed.count
    }
  end

  def legal_entity
    @legal_entity = LegalEntity.find(params[:id])
    @payment_info = @legal_entity.payment_infos.last
  end

  def paypal_accept
    payment_info = PaymentInfo.find(params[:id])
    payment_info.active!
    legal_entity = payment_info.legal_entity
    redirect_to legal_entity_path(legal_entity)
  end

  def paypal_reject
    payment_info = PaymentInfo.find(params[:id])
    payment_info.inactive!
    legal_entity = payment_info.legal_entity
    redirect_to legal_entity_path(legal_entity)
  end

  def legal_entity_accept
    legal_entity = LegalEntity.find(params[:id])
    legal_entity.accepted!
    @designer = legal_entity.sound_designer
    DesignerMailer.seller_accepted(@designer).deliver_later
    redirect_to request.referer
  end

  def legal_entity_reject
    legal_entity = LegalEntity.find(params[:id])
    legal_entity.rejected!
    redirect_to request.referer
  end

  def reject_designer
    designer = SoundDesigner.find(params[:designer_id])
    designer.rejected = true
    designer.save
    designer.sfx_packs.each { |pack| pack.removed! }
    redirect_to request.referer
  end

  def pack_submissions
    @packs = SfxPack.where.not(id: 100)
    @pack_count = {
      all: @packs.count,
      live: @packs.live.count,
      submitted: @packs.submitted.count,
      standby: @packs.standby.count,
      declined: @packs.declined.count,
      drafts: @packs.draft.count,
      removed: @packs.removed.count
    }
    @packs = @packs.sort_by(&:display_order)
  end

  def submission_accepted
    submission = DesignerSubmission.find(params[:id])
    submission.accepted!
    if User.find_by(email: submission.email)
      user = User.find_by(email: submission.email)
    else
      user = User.create(email: submission.email, password: submission.access_token, designer: true)
    end
    user.designer = true
    user.save
    submission.update(user: user)
    DesignerMailer.submission_accepted(submission).deliver_later
    redirect_to submissions_path
  end

  def submission_rejected
    submission = DesignerSubmission.find(params[:id]).rejected!
    submission.update(completed: true)
    redirect_to submissions_path
  end

  def complete_submission
    @submission = DesignerSubmission.find(params[:id])
    @submission.completion_request_sent!
    DesignerMailer.incomplete_submission(@submission).deliver_later
    redirect_to submissions_path
  end

  def resend_confirmation
    user = User.find(params[:user_id])
    user.send_confirmation_instructions
    user.update_column(:confirmation_sent_at, Time.current)
    redirect_to legal_entity_path(user.legal_entity)
  end

  def pack_accepted
    @pack = SfxPack.find(params[:id])
    @pack.live!
    PackPublishedMailer.approved(@pack).deliver_later
    redirect_to pack_submissions_path
  end

  def pack_standby
    @pack = SfxPack.find(params[:id])
    @pack.standby!
    redirect_to pack_submissions_path
  end

  def pack_rejected
    # probably need a form for rejection reasons
    @pack = SfxPack.find(params[:id])
    @pack.declined!
    redirect_to pack_submissions_path
  end

  def calculate_exchange_rate
    RateConversionJob.perform_now
    redirect_to admin_path, notice: 'USD-EUR exchange rate has been updated'
  end

  def reorder_packs
    PackOrderJob.perform_now
    redirect_to pack_submissions_path, notice: 'Packs have been re-shuffled'
  end

  def stats
    paid_orders = Order.where(status: "paid")

    orders = Order.all
    @amount_earned_today = 0
    orders.each do |order|
      @amount_earned_today += order.amount_paid_cents if order.created_at.strftime('%Y-%m-%d') == Date.today.strftime('%Y-%m-%d')
    end

    @paid_orders = paid_orders.count
    @buyers = Order.group(:user_id).count.sort_by{ |key, value| -value }.to_h.count
    @top_five = Order.group(:user_id).count.sort_by{ |key, value| -value }[0..4].to_h
    # @top_five_amount = Order.group(:user_id, :amount_cents).count.sort_by{ |key, value| -value }[0..4].to_h

    @carts = Cart.count
    @items_in_carts = Cart.all.inject(0) { |sum, cart| sum + cart.items.count }

    pack_hash = {}

    SfxPack.pluck(:title).each do |pack|
      pack_hash[pack] = 0
    end

    paid_orders.each do |order|
      if order.multiple
        order.packs.each do |pack|
          pack_hash[SfxPack.find(pack).title] += 1
        end
      else
        pack_hash[SfxPack.find(order.sfx_pack_id).title] += 1
      end
    end
    @packs = pack_hash.sort_by {|_key, value| -value}.to_h
  end

  def sales
    @all_sales = Sale.all
    # !needs adjustment: separate current sales from futur sales
    @current_sales = Sale.where("end_date >= ?", Date.current)
    @previous_sales = Sale.where("end_date <= ?", Date.current).order(end_date: :desc)
    @sale = Sale.last
  end

  def payouts
    currency_rate = CurrencyRate.where(base: "USD", target: "EUR").last.rate
    @designers = SoundDesigner.joins(:sold_items).distinct.includes(:sold_items)
    @total_payout_eur = SoldItem.pending.sum do |sold_item|
      sold_item.payout_currency == "eur" ? sold_item.payout_amount_cents : 0
    end / 100.0

    @total_payout_usd = SoldItem.pending.sum do |sold_item|
      sold_item.payout_currency == "usd" ? sold_item.payout_amount_cents : 0
    end / 100.0

    @due_payouts = @designers.map do |designer|
      sold_items = designer.sold_items&.pending&.order(created_at: :desc).where.not(amount_cents: 0)
      amount_due = sold_items.sum(:payout_amount_cents)
      # due date calculation
      if amount_due >= 50
        month = Date.today.month == 12 ? 1 : Date.today.month + 1
        year = Date.today.month == 12 ? Date.today.year + 1 : Date.today.year
        due_date = Date.new(year, month, 01)
      end

      {
        due_date: due_date,
        paypal_account: designer.user.legal_entity.payment_infos.last.paypal_account,
        amount_due_cents: amount_due,
        currency: designer.user.legal_entity.payment_infos.last.preferred_currency,
        sold_items: sold_items,
        designer: designer,
        time_period: [sold_items&.first&.created_at, sold_items&.last&.created_at]
      }
    end

    @past_payouts = Payout.paid.order(payout_date: :desc)
  end

  def agreements
    @agreements = Agreement.order(version: :desc)
  end

  private

  def check_admin
    if current_user.nil? || current_user.email != 'olivier@bamsfx.com'
      redirect_to root_path, alert: "You are not authorised to visit this page"
    end
  end
end
