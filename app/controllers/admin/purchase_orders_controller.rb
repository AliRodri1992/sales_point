# frozen_string_literal: true

module Admin
  class PurchaseOrdersController < ApplicationController
    include PurchasesAccess
    include TableListingPagination

    helper_method :order_directory_params

    before_action :set_order, only: %i[show edit update submit approve reject send_order cancel close]

    def index
      authorize new_record, :index?
      scope = policy_scope(current_organization.purchase_orders)
      @order_counts = scope.group(:status).count
      @unfiltered_count = @order_counts.values.sum
      directory = Purchases::OrderDirectory.new(scope, order_directory_params)
      @order_filter_choices = directory.choices
      filtered = directory.call
      @orders = paginate_table_listing(filtered.includes(:branch, :supplier, :currency, :purchase_order_items),
                                       table_key: 'purchase_orders')
      load_order_currency_codes
    end

    def show
      authorize @order
      @order_currency_code = Currency.with_deleted.find_by(id: @order.currency_id)&.code
    end

    def new
      @order = order_from_quotation || order_from_request || new_record
      authorize @order
      @order.purchase_order_items.build if @order.purchase_order_items.empty?
      load_purchase_catalogs
    end

    def edit
      authorize @order
      @order.purchase_order_items.build if @order.purchase_order_items.empty?
      load_purchase_catalogs
    end

    def create
      @order = new_record
      authorize @order
      @order.assign_attributes(order_params)
      if @order.save
        redirect_to admin_purchase_order_path(@order)
      else
        load_purchase_catalogs
        render :new, status: :unprocessable_content
      end
    end

    def update
      authorize @order
      if @order.update(order_params)
        redirect_to admin_purchase_order_path(@order)
      else
        load_purchase_catalogs
        render :edit, status: :unprocessable_content
      end
    end

    def submit = transition(:submit)
    def approve = transition(:approve)
    def reject = transition(:reject)
    def send_order = transition(:dispatch)
    def cancel = transition(:cancel)
    def close = transition(:close)

    private

    def load_order_currency_codes
      @order_currency_codes = Currency.with_deleted.where(id: @orders.map(&:currency_id)).pluck(:id, :code).to_h
    end

    def order_directory_params
      request.query_parameters.slice(*Purchases::OrderDirectory::PARAMETERS)
    end

    def new_record
      current_organization.purchase_orders.new(requested_by: current_user)
    end

    def order_from_quotation
      return if params[:quotation_id].blank?

      quotations = policy_scope(current_organization.purchase_quotations).accepted
      quotation = quotations.where('valid_until IS NULL OR valid_until >= ?', Date.current).find(params[:quotation_id])
      Purchases::BuildOrderFromQuotation.call(quotation:, requested_by: current_user)
    end

    def order_from_request
      return if params[:purchase_request_id].blank?

      request = policy_scope(current_organization.purchase_requests).approved.find(params[:purchase_request_id])
      Purchases::BuildOrderFromRequest.call(request:, requested_by: current_user)
    end

    def set_order
      @order = policy_scope(current_organization.purchase_orders).find(params[:id])
    end

    # Nested fields_for uses numeric-indexed hashes; preserve those attributes.
    def order_params
      # rubocop:disable-next Rails/StrongParametersExpect
      params.require(:purchase_order).permit(
        :branch_id, :supplier_id, :currency_id, :expected_on, :notes,
        :freight_amount, :insurance_amount, :exchange_rate,
        :purchase_request_id, :purchase_quotation_id,
        purchase_order_items_attributes: %i[
          id product_id supplier_product_id quantity units_per_package
          unit_price discount_percent nonrecoverable_tax
        ]
      )
    end

    def transition(action)
      authorize @order, :"#{action}?"
      Purchases::Workflow.call(order: @order, action:, user: current_user, notes: params[:notes])
      Purchases::Notify.call(record: @order, action: "order_#{action}", user: current_user)
      redirect_to admin_purchase_order_path(@order)
    rescue ArgumentError => e
      reject_purchase(e, admin_purchase_order_path(@order))
    end
  end
end
