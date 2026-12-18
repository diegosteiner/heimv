# frozen_string_literal: true

# == Schema Information
#
# Table name: agent_bookings
#
#  id                 :uuid             not null, primary key
#  accepted_request   :boolean
#  booking_agent_code :string
#  booking_agent_ref  :string
#  committed_request  :boolean
#  remarks            :text
#  tenant_email       :string
#  tenant_infos       :text
#  token              :string
#  via                :integer          default("html")
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  booking_agent_id   :bigint           not null
#  booking_id         :uuid
#  organisation_id    :bigint
#

require 'rails_helper'

RSpec.describe AgentBooking do
  describe 'booking proxies' do
    let(:organisation) { create(:organisation) }
    let(:home) { create(:home, organisation:, occupiable: true) }
    let(:category) { create(:booking_category, organisation:) }
    let(:booking) { create(:booking, organisation:, home:, initial_state: :booking_agent_request) }
    let(:agent_booking) { build(:agent_booking, booking:, organisation:) }

    it 'reads and writes booking-backed fields directly' do
      agent_booking.assign_attributes(proxy_attributes)

      expect(agent_booking.begins_at).to eq(booking.begins_at)
      expect(agent_booking.ends_at).to eq(booking.ends_at)
      expect(agent_booking.approximate_headcount).to eq(18)
      expect(agent_booking.booking_category_id).to eq(category.id)
      expect(agent_booking.committed_request).to be(true)
    end

    def proxy_attributes
      {
        begins_at: 1.month.from_now,
        ends_at: 1.month.from_now + 2.days,
        approximate_headcount: 18,
        booking_category_id: category.id,
        committed_request: true
      }
    end

    it 'infers the home from occupiable IDs' do
      agent_booking = described_class.new(organisation:)

      agent_booking.occupiable_ids = [home.id]

      expect(agent_booking.booking.home_id).to eq(home.id)
      expect(agent_booking.occupiable_ids).to eq([home.id])
    end

    it 'exposes the booking state and deadline timestamp' do
      deadline = create(:deadline, booking:)

      expect(agent_booking.booking_state).to eq('booking_agent_request')
      expect(agent_booking.deadline).to eq(deadline.at)
    end
  end

  describe '#callback_event' do
    let(:organisation) { create(:organisation) }
    let(:booking) { create(:booking, organisation:, initial_state: :booking_agent_request) }
    let(:booking_agent) { create(:booking_agent, organisation:) }
    let(:agent_booking) do
      build(:agent_booking, booking:, organisation:, booking_agent_code: booking_agent.code).tap do |record|
        record.booking_agent = booking_agent
        record.save!
      end
    end

    it 'wraps the API representation in an idempotent event envelope' do
      event = agent_booking.callback_event

      expect(event).to include(:event_id, :occurred_at, booking_state: 'booking_agent_request')
      expect(event[:agent_booking]).to include(
        'token' => agent_booking.token,
        'booking_state' => 'booking_agent_request'
      )
      expect(event[:agent_booking]).not_to have_key('booking')
    end
  end

  describe '#assign_booking_agent' do
    let(:organisation) { create(:organisation) }
    let(:booking) { create(:booking, organisation:) }
    let(:agent_booking) { build(:agent_booking, booking:) }
    let(:booking_agent) { create(:booking_agent, organisation: booking.organisation, code: 'CODE123') }

    it do
      agent_booking.booking_agent_code = booking_agent.code
      expect(agent_booking.save).to be(true)
      expect(agent_booking.booking_agent).to eq(booking_agent)
    end
  end
end
