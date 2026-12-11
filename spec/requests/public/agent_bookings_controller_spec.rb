# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Public::AgentBookings JSON API' do
  let(:organisation) { create(:organisation) }
  let(:home) { create(:home, organisation:) }
  let(:booking) { create(:booking, home:, organisation:, initial_state: :definitive_request) }
  let(:booking_agent) { create(:booking_agent, organisation:) }
  let(:agent_booking) do
    ab = build(:agent_booking, booking:, organisation:, booking_agent_code: booking_agent.code)
    ab.booking_agent = booking_agent
    ab.save!
    ab
  end

  shared_examples 'returns JSON response' do
    it 'returns JSON content type' do
      expect(response.content_type).to include('json')
    end
  end

  shared_examples 'includes agent booking fields' do
    it 'includes all required agent booking fields' do
      json_response = response.parsed_body
      expect(json_response).to include(
        'id',
        'booking_agent_ref',
        'booking_agent_id',
        'booking_agent_name',
        'links'
      )
      expect(json_response['links']).to include('edit', 'show')
    end
  end

  shared_examples 'includes booking association' do
    it 'includes booking with occupancies and organisation' do
      json_response = response.parsed_body
      expect(json_response['booking']).to include('id', 'occupancies', 'organisation')
    end
  end

  describe 'GET /public/agent_bookings/:id' do
    subject(:json_response) { get "/#{organisation.slug}/agent_bookings/#{agent_booking.id}.json" }

    before { json_response }

    it_behaves_like 'returns JSON response'
    it_behaves_like 'includes agent booking fields'
    it_behaves_like 'includes booking association'

    it 'returns 200 OK' do
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET /public/agent_bookings/:id by token' do
    subject(:make_request) { get "/#{organisation.slug}/agent_bookings/#{agent_booking.token}.json" }

    before do
      agent_booking.update(token: 'valid-token-123')
      make_request
    end

    it_behaves_like 'returns JSON response'
    it_behaves_like 'includes agent booking fields'

    it 'finds and returns agent booking by token with correct ID' do
      json_response = response.parsed_body
      expect(json_response['id']).to eq(agent_booking.id.to_s)
    end
  end

  describe 'GET /public/agent_bookings/:id/edit' do
    subject(:make_request) { get "/#{organisation.slug}/agent_bookings/#{agent_booking.id}/edit.json" }

    before { make_request }

    it_behaves_like 'returns JSON response'
    it_behaves_like 'includes agent booking fields'
    it_behaves_like 'includes booking association'

    it 'returns 200 OK' do
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET /public/agent_bookings/new' do
    subject(:make_request) { get "/#{organisation.slug}/agent_bookings/new.json" }

    before { make_request }

    it_behaves_like 'returns JSON response'

    it 'returns 200 OK with booking and agent booking fields' do
      json_response = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(json_response).to include('booking', 'booking_agent_ref')
    end
  end

  describe 'GET /public/agent_bookings/new with booking params' do
    subject(:make_request) do
      get "/#{organisation.slug}/agent_bookings/new.json", params: {
        booking: { begins_at: 2.days.from_now, ends_at: 5.days.from_now }
      }
    end

    before { make_request }

    it_behaves_like 'returns JSON response'

    it 'includes booking with begins_at and ends_at' do
      json_response = response.parsed_body
      expect(json_response['booking']).to include('begins_at', 'ends_at')
    end
  end

  describe 'POST /public/agent_bookings' do
    subject(:make_request) { post "/#{organisation.slug}/agent_bookings.json", params: valid_params }

    let(:valid_params) do
      {
        agent_booking: {
          booking_agent_ref: 'REF-123',
          booking_agent_code: booking_agent.code,
          booking_attributes: {
            begins_at: 2.days.from_now,
            ends_at: 5.days.from_now,
            home_id: home.id
          }
        }
      }
    end

    before { make_request }

    it_behaves_like 'returns JSON response'
    it_behaves_like 'includes agent booking fields'
    it_behaves_like 'includes booking association'

    it 'returns 201 Created and creates agent booking with correct ref' do
      expect(AgentBooking.count).to eq(1)
      expect(response).to have_http_status(:created)
      json_response = response.parsed_body
      expect(json_response['booking_agent_ref']).to eq('REF-123')
    end
  end

  describe 'POST /public/agent_bookings with invalid params' do
    subject(:make_request) { post "/#{organisation.slug}/agent_bookings.json", params: invalid_params }

    let(:invalid_params) do
      {
        agent_booking: {
          booking_agent_ref: ''
        }
      }
    end

    before { make_request }

    it_behaves_like 'returns JSON response'

    it 'returns 422 Unprocessable Entity and does not create agent booking' do
      expect(response).to have_http_status(:unprocessable_content)
      expect(AgentBooking.count).to eq(0)
    end
  end

  describe 'PATCH /public/agent_bookings/:id' do
    subject(:make_request) do
      patch "/#{organisation.slug}/agent_bookings/#{agent_booking.id}.json", params: update_params
    end

    let(:update_params) do
      {
        agent_booking: {
          booking_agent_ref: 'UPDATED-REF'
        }
      }
    end

    before { make_request }

    it_behaves_like 'returns JSON response'
    it_behaves_like 'includes agent booking fields'
    it_behaves_like 'includes booking association'

    it 'returns 200 OK and updates agent booking with new ref in response' do
      expect(response).to have_http_status(:ok)
      agent_booking.reload
      expect(agent_booking.booking_agent_ref).to eq('UPDATED-REF')
      json_response = response.parsed_body
      expect(json_response['booking_agent_ref']).to eq('UPDATED-REF')
    end
  end

  describe 'PATCH /public/agent_bookings/:id by token' do
    subject(:make_request) do
      patch "/#{organisation.slug}/agent_bookings/#{agent_booking.token}.json", params: update_params
    end

    let(:update_params) do
      {
        agent_booking: {
          booking_agent_ref: 'TOKEN-REF'
        }
      }
    end

    before do
      agent_booking.update(token: 'valid-token-456')
      make_request
    end

    it_behaves_like 'returns JSON response'

    it 'finds and updates agent booking by token' do
      agent_booking.reload
      expect(agent_booking.booking_agent_ref).to eq('TOKEN-REF')
    end
  end

  describe 'JSON response with booking agent name' do
    before do
      booking_agent.update(name: 'Test Booking Agent')
    end

    it 'includes booking_agent_name in GET show' do
      get "/#{organisation.slug}/agent_bookings/#{agent_booking.id}.json"
      json_response = response.parsed_body
      expect(json_response['booking_agent_name']).to eq('Test Booking Agent')
    end

    it 'includes booking_agent_name in GET edit' do
      get "/#{organisation.slug}/agent_bookings/#{agent_booking.id}/edit.json"
      json_response = response.parsed_body
      expect(json_response['booking_agent_name']).to eq('Test Booking Agent')
    end

    it 'includes booking_agent_name in PATCH update' do
      patch "/#{organisation.slug}/agent_bookings/#{agent_booking.id}.json", params: {
        agent_booking: { booking_agent_ref: 'REF-789' }
      }
      json_response = response.parsed_body
      expect(json_response['booking_agent_name']).to eq('Test Booking Agent')
    end
  end
end
