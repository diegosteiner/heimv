# frozen_string_literal: true

class AddWebhookUrlToBookingAgents < ActiveRecord::Migration[8.1]
  def change
    add_column :booking_agents, :wehbook_url, :string, null: true
    add_column :agent_bookings, :via, :integer, default: 0
  end
end
