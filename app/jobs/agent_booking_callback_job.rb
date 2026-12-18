# frozen_string_literal: true

class AgentBookingCallbackJob < ApplicationJob
  queue_as :default

  class DeliveryError < StandardError; end

  retry_on DeliveryError, Faraday::Error, wait: ->(executions) { 2**executions }, attempts: 3

  def perform(agent_booking_id, event = nil)
    agent_booking = AgentBooking.find(agent_booking_id)
    webhook_url = agent_booking.booking_agent.webhook_url

    return if webhook_url.blank?

    event ||= agent_booking.callback_event
    deliver(webhook_url, event)
  end

  private

  def deliver(webhook_url, event)
    response = Faraday.post(webhook_url) do |request|
      request.headers['Content-Type'] = 'application/json'
      request.body = event.to_json
    end

    unless response.success?
      raise DeliveryError, "Webhook request failed with status #{response.status}: #{response.body}"
    end

    response
  end
end
