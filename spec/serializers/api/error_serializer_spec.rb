# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Api::ErrorSerializer do
  it 'serializes validation errors without optional fields' do
    json = described_class.render_as_json(
      code: 'unprocessable_content',
      error: 'Invalid request',
      details: { booking_agent_code: ['is invalid'] }
    )

    expect(json).to eq(
      'code' => 'unprocessable_content',
      'error' => 'Invalid request',
      'details' => { 'booking_agent_code' => ['is invalid'] }
    )
  end

  it 'serializes rate-limit retry information' do
    json = described_class.render_as_json(
      code: 'rate_limited',
      error: 'Too many requests',
      retry_after: 60
    )

    expect(json).to eq(
      'code' => 'rate_limited',
      'error' => 'Too many requests',
      'retry_after' => 60
    )
  end
end
