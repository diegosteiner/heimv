# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AgentBookingCallbackJob do
  let(:organisation) { create(:organisation) }
  let(:home) { create(:home, organisation:) }
  let(:booking) { create(:booking, home:, organisation:, initial_state: :definitive_request) }
  let(:booking_agent) { create(:booking_agent, organisation:, wehbook_url: 'https://example.com/webhook') }
  let(:agent_booking) do
    ab = build(:agent_booking, booking:, organisation:, booking_agent_code: booking_agent.code)
    ab.booking_agent = booking_agent
    ab.save!
    ab
  end

  describe '#perform' do
    let(:response) { instance_double(Faraday::Response, success?: true, status: 200, body: '') }
    let(:event) { agent_booking.callback_event }

    before do
      allow(Faraday).to receive(:post).and_return(response)
    end

    it 'makes a POST request to webhook URL with Content-Type header' do
      described_class.perform_now(agent_booking.id)
      expect(Faraday).to have_received(:post).with(booking_agent.wehbook_url)
    end

    it 'sets Content-Type header to application/json' do
      headers = {}
      allow(Faraday).to receive(:post) do |_url, &block|
        req = instance_double(Faraday::Request)
        allow(req).to receive(:body=)
        allow(req).to receive(:headers).and_return(headers)
        block.call(req)
        response
      end

      described_class.perform_now(agent_booking.id)
      expect(headers['Content-Type']).to eq('application/json')
    end

    it 'posts the event envelope as JSON' do
      body = nil
      allow(Faraday).to receive(:post) do |_url, &block|
        request = instance_double(Faraday::Request)
        allow(request).to receive(:body=) { |value| body = value }
        allow(request).to receive(:headers).and_return({})
        block.call(request)
        response
      end

      described_class.perform_now(agent_booking.id, event)

      expect(JSON.parse(body, symbolize_names: true)).to eq(event.deep_stringify_keys.deep_symbolize_keys)
    end

    context 'when webhook_url is blank' do
      let(:booking_agent_no_webhook) do
        create(:booking_agent, organisation:, wehbook_url: nil)
      end

      let(:agent_booking_no_webhook) do
        ab = build(:agent_booking, booking:, organisation:, booking_agent_code: booking_agent_no_webhook.code)
        ab.booking_agent = booking_agent_no_webhook
        ab.save!
        ab
      end

      it 'does not make a request' do
        allow(Faraday).to receive(:post)
        described_class.perform_now(agent_booking_no_webhook.id)
        expect(Faraday).not_to have_received(:post)
      end
    end

    context 'when webhook request fails' do
      let(:failed_response) { instance_double(Faraday::Response, success?: false, status: 500, body: 'Internal Server Error') }

      before do
        allow(Faraday).to receive(:post).and_return(failed_response)
      end

      it 'raises an error on HTTP failure' do
        expect do
          described_class.new.perform(agent_booking.id, event)
        end.to raise_error(AgentBookingCallbackJob::DeliveryError, /Webhook request failed with status 500/)
      end
    end

    it 'successfully posts to HTTPS URLs' do
      https_agent = create(:booking_agent, organisation:, wehbook_url: 'https://secure.example.com/webhook')
      ab_https = build(:agent_booking, booking:, organisation:, booking_agent_code: https_agent.code)
      ab_https.booking_agent = https_agent
      ab_https.save!

      described_class.perform_now(ab_https.id)
      expect(Faraday).to have_received(:post).with('https://secure.example.com/webhook')
    end

    it 'successfully posts to HTTP URLs' do
      http_agent = create(:booking_agent, organisation:, wehbook_url: 'http://insecure.example.com/webhook')
      ab_http = build(:agent_booking, booking:, organisation:, booking_agent_code: http_agent.code)
      ab_http.booking_agent = http_agent
      ab_http.save!

      described_class.perform_now(ab_http.id)
      expect(Faraday).to have_received(:post).with('http://insecure.example.com/webhook')
    end
  end

  it 'queues a stable event snapshot for JSON agent booking updates' do # rubocop:disable RSpec/ExampleLength
    with_test_queue do
      agent_booking.via_json!

      expect do
        agent_booking.update!(booking_agent_ref: 'UPDATED')
      end.to have_enqueued_job(described_class).with(
        agent_booking.id,
        hash_including(
          event_id: kind_of(String),
          occurred_at: kind_of(String),
          booking_state: 'definitive_request',
          agent_booking: hash_including('booking_agent_ref' => 'UPDATED')
        )
      )
    end
  end # rubocop:enable RSpec/ExampleLength

  it 'queues a stable event snapshot for booking state transitions' do # rubocop:disable RSpec/ExampleLength
    with_test_queue do
      agent_booking.via_json!

      expect do
        agent_booking.booking.booking_flow.transition_to(:provisional_request)
      end.to have_enqueued_job(described_class).with(
        agent_booking.id,
        hash_including(
          booking_state: 'provisional_request',
          agent_booking: hash_including('booking_state' => 'provisional_request')
        )
      )
    end
  end # rubocop:enable RSpec/ExampleLength

  def with_test_queue
    queue_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    yield
  ensure
    ActiveJob::Base.queue_adapter = queue_adapter
  end
end
