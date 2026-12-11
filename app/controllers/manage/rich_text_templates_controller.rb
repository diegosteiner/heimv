# frozen_string_literal: true

module Manage
  class RichTextTemplatesController < BaseController
    load_and_authorize_resource :rich_text_template
    respond_to :json
    before_action :set_filter, only: :index
    helper_method :rich_text_templates_by_booking_action, :rich_text_templates_by_booking_state,
                  :rich_text_templates_by_rest, :rich_text_templates_by_document

    def index
      rich_text_template_service = RichTextTemplateService.new(current_organisation)
      @filter.rich_text_template_service = rich_text_template_service
      @rich_text_templates = @rich_text_templates.ordered.where(organisation: current_organisation)
      @rich_text_templates = @filter.apply(@rich_text_templates) if @filter.any?

      @missing_templates = rich_text_template_service.missing_templates
    end

    def show
      respond_with :manage, @rich_text_template
    end

    def edit
      respond_with :manage, @rich_text_template
    end

    def create_missing
      created = RichTextTemplateService.new(current_organisation).create_missing!(enable_optional: false)
      redirect_to manage_rich_text_templates_path,
                  notice: t('manage.rich_text_templates.index.created_missing',
                            count: created.count,
                            list: created.map(&:title).to_sentence)
    end

    def create
      @rich_text_template.organisation = current_organisation
      @rich_text_template.save
      respond_with :manage, @rich_text_template.becomes(RichTextTemplate)
    end

    def update
      load_defaults = params.dig(:rich_text_template, :load_defaults)
      @rich_text_template.assign_attributes(rich_text_template_params)
      @rich_text_template.load_defaults(locales: load_defaults) if load_defaults.present?
      @rich_text_template.save
      respond_with :manage, @rich_text_template.becomes(RichTextTemplate)
    end

    def destroy
      @rich_text_template.destroy
      respond_with :manage, @rich_text_template, location: -> { manage_rich_text_templates_path }
    end

    private

    def set_filter
      @filter ||= RichTextTemplate::Filter.new(params[:filter]&.permit(:q, :key, :active).to_h) # rubocop:disable Naming/MemoizedInstanceVariableName
    end

    def rich_text_template_params
      RichTextTemplateParams.new(params.require(:rich_text_template)).permitted
    end

    def rich_text_templates_by_booking_state
      template_keys = current_organisation.booking_flow_class.state_classes.values
      template_keys.to_h do |booking_state|
        templates = booking_state.rich_text_templates.keys.map do |key|
          @rich_text_templates.find_by(key:)
        end
        [booking_state, templates.compact_blank]
      end
    end

    def rich_text_templates_by_booking_action
      template_keys = current_organisation.booking_flow_class.manage_actions.values +
                      current_organisation.booking_flow_class.tenant_actions.values
      template_keys.to_h do |booking_action_class|
        templates = booking_action_class.rich_text_templates.keys.map do |key|
          @rich_text_templates.find_by(key:)
        end
        [booking_action_class, templates.compact_blank]
      end
    end

    def rich_text_templates_by_document
      {
        Invoices::Offer => @rich_text_templates.where(key: :invoices_offer_text),
        Invoices::Deposit => @rich_text_templates.where(key: :invoices_deposit_text),
        Invoices::Invoice => @rich_text_templates.where(key: :invoices_invoice_text),
        Invoices::LateNotice => @rich_text_templates.where(key: :invoices_late_notice_text),
        Contract => @rich_text_templates.where(key: :contract_text),
        PaymentInfos::TextPaymentInfo => @rich_text_templates.where(key: :text_payment_info_text),
        PaymentInfos::ForeignPaymentInfo => @rich_text_templates.where(key: :foreign_payment_info_text),
        PaymentInfos::Refund => @rich_text_templates.where(key: :refund_payment_info_text),
        Payment => @rich_text_templates.where(key: %i[operator_payment_confirmation_notification
                                                      payment_confirmation_notification])
      }.filter { _2.present? }
    end

    def rich_text_templates_by_rest
      @rich_text_templates.to_a -
        rich_text_templates_by_booking_action.values.flatten -
        rich_text_templates_by_document.values.flatten -
        rich_text_templates_by_booking_state.values.flatten
    end
  end
end
