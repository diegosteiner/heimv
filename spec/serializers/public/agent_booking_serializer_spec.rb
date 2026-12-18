# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Public::AgentBookingSerializer do
  let(:organisation) { create(:organisation) }
  let(:booking) { create(:booking, organisation:, initial_state: :booking_agent_request) }
  let(:booking_agent) { create(:booking_agent, organisation:) }
  let(:agent_booking) do
    create(:agent_booking, organisation:, booking:, booking_agent:, booking_agent_code: booking_agent.code,
                           tenant_email: 'tenant@example.com', tenant_infos: 'Tenant information')
  end
  let(:expected_api_links) do
    {
      'update' => api_v1_agent_booking_url(agent_booking.token, org: organisation, locale: I18n.locale),
      'commit' => invoke_action_api_v1_agent_booking_url(
        agent_booking.token,
        action_id: :commit_booking_agent_request,
        org: organisation,
        locale: I18n.locale
      ),
      'cancel' => invoke_action_api_v1_agent_booking_url(
        agent_booking.token,
        action_id: :cancel,
        org: organisation,
        locale: I18n.locale
      )
    }
  end

  it 'preserves the legacy default view' do
    json = described_class.render_as_json(agent_booking,
                                          include: described_class::DEFAULT_INCLUDES)

    expect(json).to include('id', 'booking_agent_name', 'links', 'booking')
  end

  it 'renders the flat OpenAPI view without legacy fields' do
    json = described_class.render_as_json(agent_booking, view: :api)

    expect(json.keys).to match_array(%w[
                                       accepted_request booking_agent_code booking_agent_ref
                                       committed_request remarks tenant_email tenant_infos token created_at updated_at
                                       booking_agent_id begins_at ends_at approximate_headcount occupiable_ids
                                       booking_category_id deadline booking_state links
                                     ])
    expect(json).not_to include('id', 'booking', 'booking_agent_name', 'via')
  end

  it 'renders API update and invokable action links' do
    json = described_class.render_as_json(agent_booking, view: :api)

    expect(json['links']).to eq(expected_api_links)
  end

  it 'returns nil for an action link that cannot be invoked' do
    agent_booking.booking.update!(committed_request: true)

    links = described_class.render_as_json(agent_booking, view: :api).fetch('links')

    expect(links['commit']).to be_nil
    expect(links['cancel']).to be_present
  end

  it 'returns nil for the cancel link after the request is cancelled' do
    agent_booking.booking.booking_flow.transition_to(:cancelled_request)

    links = described_class.render_as_json(agent_booking, view: :api).fetch('links')

    expect(links['cancel']).to be_nil
  end
end
