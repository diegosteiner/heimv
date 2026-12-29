# frozen_string_literal: true

module Manage
  class NotificationSerializer < ApplicationSerializer
    identifier :id

    fields :cc, :deliver_cc, :deliver_to, :delivered_at, :sent_at, :to, :created_at, :updated_at

    association :mail_template, blueprint: RichTextTemplateSerializer
  end
end
