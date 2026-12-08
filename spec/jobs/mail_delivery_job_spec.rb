# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MailDeliveryJob do
  let(:organisation) { create(:organisation, deliver_notifications: true) }
  let(:booking) { create(:booking, organisation:) }
  let(:notification) { create(:notification, booking:) }

  describe '#handle_backoff' do
    it 'disables organisation notifications' do
      job = described_class.new
      job.arguments = ['OrganisationMailer', 'booking_email', { 'notification' => notification }]
      allow(job).to receive(:executions).and_return(5)

      expect { job.send(:handle_backoff, job) }.to change {
        organisation.reload.deliver_notifications
      }.from(true).to(false)
    end
  end
end
