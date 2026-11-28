require 'rails_helper'

RSpec.describe PackOrderJob, type: :job do
  describe "#perform" do
    it "assigns sequential display orders to live packs except pack 100" do
      live_scope = double
      excluded_scope = double
      pack_scope = double
      packs = [instance_double(SfxPack), instance_double(SfxPack)]

      allow(SfxPack).to receive(:live).and_return(live_scope)
      allow(live_scope).to receive(:where).and_return(excluded_scope)
      allow(excluded_scope).to receive(:not).with(id: 100).and_return(pack_scope)
      allow(pack_scope).to receive(:to_a).and_return(packs)

      assigned_orders = {}
      packs.each do |pack|
        allow(pack).to receive(:update!) do |attributes|
          assigned_orders[pack] = attributes.fetch(:display_order)
        end
      end

      described_class.perform_now

      packs.each { |pack| expect(pack).to have_received(:update!).once }
      expect(assigned_orders.values).to contain_exactly(1, 2)
    end
  end
end
