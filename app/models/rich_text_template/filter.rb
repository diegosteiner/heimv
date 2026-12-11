# frozen_string_literal: true

class RichTextTemplate
  class Filter < ApplicationFilter
    attr_accessor :rich_text_template_service

    attribute :q
    attribute :key
    attribute :active

    filter :q do |rich_text_templates|
      next rich_text_templates if q.blank? || rich_text_template_service.blank?

      rich_text_templates.where(id: rich_text_template_service.find_in_templates(q).map(&:id))
    end

    filter :key do |rich_text_templates|
      rich_text_templates.where(key:) if key.present?
    end

    filter :active do |rich_text_templates|
      rich_text_templates.where(active:) unless active.nil?
    end
  end
end
