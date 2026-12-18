# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::AgentBookings' do
  let(:organisation) { create(:organisation) }
  let(:home) { create(:home, organisation:, occupiable: true) }
  let(:category) { create(:booking_category, organisation:) }
  let(:booking_agent) { create(:booking_agent, organisation:) }
  let(:begins_at) { 2.months.from_now.change(hour: 9) }
  let(:ends_at) { (begins_at + 2.days).change(hour: 14) }
  let(:collection_path) { "/#{organisation.slug}/api/v1/agent_bookings" }
  let(:valid_agent_booking) do
    {
      begins_at:,
      ends_at:,
      occupiable_ids: [home.id],
      booking_agent_code: booking_agent.code,
      booking_agent_ref: 'AGENT-123',
      approximate_headcount: 12,
      booking_category_id: category.id,
      tenant_email: 'tenant@example.com',
      tenant_infos: 'Pfadi Muster',
      remarks: 'Requested by the agent'
    }
  end
  let(:api_fields) do
    %w[
      accepted_request booking_agent_code booking_agent_ref committed_request remarks tenant_email tenant_infos token
      created_at updated_at booking_agent_id begins_at ends_at approximate_headcount occupiable_ids booking_category_id
      deadline booking_state links
    ]
  end

  def post_agent_booking(attributes = valid_agent_booking)
    post collection_path, params: attributes, as: :json
  end

  def patch_agent_booking(token, attributes = {})
    patch "#{collection_path}/#{token}", params: attributes, as: :json
  end

  def invoke_agent_booking_action(token, action_id)
    post "#{collection_path}/#{token}/actions/#{action_id}", as: :json
  end

  describe 'POST /:organisation/api/v1/agent_bookings' do
    it 'creates a request from a direct payload and returns the API shape' do
      post_agent_booking

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include(
        'booking_agent_code' => booking_agent.code,
        'booking_agent_ref' => 'AGENT-123',
        'occupiable_ids' => [home.id],
        'booking_state' => 'open_request'
      )
      expect(response.parsed_body['token']).to be_present
      expect(response.parsed_body['links'].keys).to match_array(%w[update commit cancel])
    end

    it 'creates a request without a tenant email' do
      post_agent_booking(valid_agent_booking.except(:tenant_email))

      expect(response).to have_http_status(:created)
      expect(response.parsed_body['tenant_email']).to be_nil
    end

    it 'requires tenant infos' do
      post_agent_booking(valid_agent_booking.except(:tenant_infos))

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body['details']).to include('tenant_infos')
    end

    it 'does not invoke an action supplied in the request body' do
      post_agent_booking(valid_agent_booking.merge(booking_action: 'cancel'))

      expect(response).to have_http_status(:created)
      expect(response.parsed_body['booking_state']).to eq('open_request')
    end

    it 'returns 403 for an invalid booking agent code' do
      post_agent_booking(valid_agent_booking.merge(booking_agent_code: 'invalid'))

      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body).to include('code' => 'forbidden')
    end

    it 'returns 409 for an occupancy conflict' do
      create(:booking,
             organisation:,
             home:,
             begins_at:,
             ends_at:,
             conflict_type: :occupied,
             initial_state: :definitive_request)
      post_agent_booking

      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body).to include('code' => 'conflict')
    end

    it 'returns 422 with field details for other validation errors' do
      post_agent_booking(valid_agent_booking.merge(tenant_email: 'invalid'))

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to include('code' => 'unprocessable_content')
      expect(response.parsed_body['details']).to include('tenant_email')
    end

    it 'returns 429 when the agent reaches its open request limit' do
      booking_agent.update!(max_open_requests: 1)
      post_agent_booking
      AgentBooking.last.booking.booking_flow.transition_to(:booking_agent_request)

      post_agent_booking(valid_agent_booking.merge(
                           begins_at: begins_at + 1.month,
                           ends_at: ends_at + 1.month,
                           booking_agent_ref: 'AGENT-456'
                         ))

      expect(response).to have_http_status(:too_many_requests)
      expect(response.parsed_body).to include('code' => 'too_many_open_requests')
    end
  end

  describe 'PATCH /:organisation/api/v1/agent_bookings/:token' do
    before { post_agent_booking }

    let(:agent_booking) { AgentBooking.last }

    it 'accepts a direct partial payload' do
      patch_agent_booking(agent_booking.token, booking_agent_ref: 'UPDATED')

      expect(response).to have_http_status(:ok)
      expect(agent_booking.reload.booking_agent_ref).to eq('UPDATED')
      expect(response.parsed_body.keys).to match_array(api_fields)
    end

    it 'does not invoke an action supplied in the request body' do
      patch_agent_booking(agent_booking.token, booking_action: 'cancel')

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['booking_state']).to eq('open_request')
    end

    it 'allows updates while the agent is at its open request limit' do
      booking_agent.update!(max_open_requests: 1)

      patch_agent_booking(agent_booking.token, booking_agent_ref: 'STILL-ALLOWED')

      expect(response).to have_http_status(:ok)
    end

    it 'returns 404 for an unknown token' do
      patch_agent_booking('unknown', booking_agent_ref: 'UPDATED')

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).to include('code' => 'not_found')
    end
  end

  describe 'POST /:organisation/api/v1/agent_bookings/:token/actions/:action_id' do
    before { post_agent_booking }

    let(:agent_booking) { AgentBooking.last }

    it 'cancels an agent booking' do
      invoke_agent_booking_action(agent_booking.token, 'cancel')

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['booking_state']).to eq('cancelled_request')
    end

    it 'commits a booking agent request' do
      agent_booking.booking.booking_flow.transition_to(:booking_agent_request)
      allow(MailTemplate).to receive(:use!)
      allow(MailTemplate).to receive(:use)

      invoke_agent_booking_action(agent_booking.token, 'commit_booking_agent_request')

      expect(response).to have_http_status(:ok), response.body
      expect(response.parsed_body).to include(
        'committed_request' => true,
        'booking_state' => 'awaiting_tenant'
      )
    end

    %i[tenant_email tenant_infos].each do |attribute|
      it "returns 422 when #{attribute} is missing for commit" do
        agent_booking.update!(attribute => nil)
        agent_booking.booking.booking_flow.transition_to(:booking_agent_request)

        invoke_agent_booking_action(agent_booking.token, 'commit_booking_agent_request')

        expect(response).to have_http_status(:unprocessable_content)
        expect(agent_booking.booking.reload.committed_request).to be_falsey
      end
    end

    it 'returns 403 for an unsupported action ID' do
      invoke_agent_booking_action(agent_booking.token, 'unknown')

      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body).to include('code' => 'forbidden')
    end

    it 'returns 422 when a supported action is not currently allowed' do
      agent_booking.booking.booking_flow.transition_to(:booking_agent_request)
      allow(MailTemplate).to receive(:use!)
      allow(MailTemplate).to receive(:use)
      invoke_agent_booking_action(agent_booking.token, 'commit_booking_agent_request')
      invoke_agent_booking_action(agent_booking.token, 'commit_booking_agent_request')

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body['details']).to include('booking.base')
    end

    it 'returns 404 for an unknown token' do
      invoke_agent_booking_action('unknown', 'cancel')

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).to include('code' => 'not_found')
    end
  end
end
