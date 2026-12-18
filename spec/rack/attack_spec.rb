# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Rack::Attack do
  describe '.throttled_responder' do
    it 'returns the API error shape and retry headers' do
      request = Struct.new(:env).new({ 'rack.attack.match_data' => { period: 60 } })

      status, headers, body = described_class.throttled_responder.call(request)

      expect(status).to eq(429)
      expect(headers).to include('Retry-After' => '60')
      expect(JSON.parse(body.first)).to include(
        'code' => 'rate_limited',
        'error' => 'Too many requests',
        'retry_after' => 60
      )
    end
  end
end
