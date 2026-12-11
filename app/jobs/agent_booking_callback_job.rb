# frozen_string_literal: true

class AgentBookingCallbackJob < ApplicationJob
  queue_as :default

  def perform(agent_booking_id)
    agent_booking = AgentBooking.find(agent_booking_id)
    webhook_url = agent_booking.booking_agent.wehbook_url

    return if webhook_url.blank?

    body = Public::AgentBookingSerializer.render_as_json(agent_booking,
                                                         include: Public::AgentBookingSerializer::DEFAULT_INCLUDES,
                                                         view: :agent_booking_callback)
    response = Faraday.post(webhook_url) do |request|
      request.headers['Content-Type'] = 'application/json'
      request.body = body
    end

    raise "Webhook request failed with status #{response.status}: #{response.body}" unless response.success?

    response
  end
end
