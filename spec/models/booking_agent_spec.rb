# frozen_string_literal: true

# == Schema Information
#
# Table name: booking_agents
#
#  id                       :bigint           not null, primary key
#  address                  :text
#  code                     :string
#  email                    :string
#  max_open_requests        :integer
#  name                     :string
#  provision                :decimal(, )
#  request_deadline_minutes :integer          default(14400)
#  wehbook_url              :string
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  organisation_id          :bigint           not null
#

require 'rails_helper'

RSpec.describe BookingAgent do
  describe '#open_request_limit_reached?' do
    let(:organisation) { create(:organisation) }
    let(:booking_agent) { create(:booking_agent, organisation:, max_open_requests: 1) }

    def add_request(state)
      booking = create(:booking, organisation:, initial_state: state)
      create(:agent_booking, booking:, organisation:, booking_agent:, booking_agent_code: booking_agent.code)
    end

    it 'counts booking_agent_request and awaiting_tenant requests' do
      add_request(:booking_agent_request)

      expect(booking_agent.open_request_limit_reached?).to be(true)
      booking_agent.update!(max_open_requests: 2)
      add_request(:awaiting_tenant)
      expect(booking_agent.open_request_limit_reached?).to be(true)
    end

    it 'does not count terminal or unmanaged states' do
      add_request(:expired_request)

      expect(booking_agent.open_request_limit_reached?).to be(false)
    end

    it 'is uncapped when max_open_requests is blank' do
      add_request(:booking_agent_request)
      booking_agent.update!(max_open_requests: nil)

      expect(booking_agent.open_request_limit_reached?).to be(false)
    end

    it 'requires a positive integer when configured' do
      booking_agent.max_open_requests = 0

      expect(booking_agent).not_to be_valid
    end
  end
end
