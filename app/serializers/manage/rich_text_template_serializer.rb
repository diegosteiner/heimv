# frozen_string_literal: true

module Manage
  class RichTextTemplateSerializer < ApplicationSerializer
    identifier :id
    fields :key

    view :export do
      fields :title_i18n, :body_i18n
    end
  end
end
