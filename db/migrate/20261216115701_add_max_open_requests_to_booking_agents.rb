# frozen_string_literal: true

class AddMaxOpenRequestsToBookingAgents < ActiveRecord::Migration[8.1]
  def change
    add_column :booking_agents, :max_open_requests, :integer
  end
end
