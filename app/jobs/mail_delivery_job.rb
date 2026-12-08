# frozen_string_literal: true

class MailDeliveryJob < ActionMailer::MailDeliveryJob
  retry_on Net::SMTPFatalError, Net::SMTPAuthenticationError, Net::ReadTimeout, ActiveJob::DeserializationError,
           wait: 30.seconds, attempts: 5

  after_discard do |job, exception|
    Sentry.with_scope do |scope|
      scope.set_context('mail', job.serialize)
      Sentry.capture_exception(exception)
    end

    Rails.logger.error(exception.message)
    ExceptionNotifier.notify_exception(exception, data: job.serialize)

    handle_backoff(job) if exception.is_a? Net::SMTPAuthenticationError
    raise exception
  end

  private

  def handle_backoff(job)
    notification = extract_notification(job)
    return unless notification && job.executions >= 5

    notification.organisation.update(deliver_notifications: false)
    Rails.logger.warn("Disabled notifications for #{notification.organisation.slug} after 5 delivery attempts")
  end

  def extract_notification(job)
    case job.arguments
    in ['OrganisationMailer', 'booking_email', Hash => params]
      params.values.find { it.is_a?(Notification) }
    end
  rescue StandardError
    nil
  end
end
