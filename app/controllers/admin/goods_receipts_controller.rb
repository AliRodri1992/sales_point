# frozen_string_literal: true

module Admin
  class GoodsReceiptsController < ApplicationController
    include PurchasesAccess
    include TableListingPagination

    QUANTITY_FIELDS = %w[delivered_quantity accepted_quantity damaged_quantity].freeze

    before_action :set_order, only: %i[index new create], if: -> { params[:purchase_order_id].present? }

    def index
      authorize GoodsReceipt.new(organization: current_organization), :index?
      scope = receipt_scope
      @receipt_counts = scope.group(:status).count
      @unfiltered_count = @receipt_counts.values.sum
      @document_directory = Purchases::DocumentDirectory.new(scope, request.query_parameters.with_indifferent_access)
      @receipts = paginate_table_listing(@document_directory.call.includes(:branch, purchase_order: :supplier),
                                         table_key: 'goods_receipts')
    end

    def show
      @receipt = policy_scope(current_organization.goods_receipts).find(params[:id])
      authorize @receipt
    end

    def new
      authorize GoodsReceipt.new(organization: current_organization), :create?
      return select_order unless @order

      raise ActiveRecord::RecordNotFound unless receivable_order?(@order)

      @receipt = @order.goods_receipts.new(organization: current_organization)
      authorize @receipt
    end

    def create
      authorize GoodsReceipt.new(organization: current_organization), :create?
      @receipt = post_receipt
      Purchases::Notify.call(record: @receipt, action: 'receipt_posted', user: current_user)
      redirect_to admin_goods_receipt_path(@receipt)
    rescue ActiveRecord::RecordInvalid, ArgumentError, ActiveRecord::RecordNotUnique => e
      render_receipt_error(e)
    end

    private

    def receipt_scope
      scope = policy_scope(current_organization.goods_receipts).joins(:branch, purchase_order: :supplier)
      @order ? scope.where(purchase_order_id: @order.id) : scope
    end

    def post_receipt
      Purchases::Receive.call(
        order: @order, user: current_user, idempotency_key: params.require(:idempotency_key),
        entries: receiving_entries, notes: params[:notes], actual_costs: actual_cost_params
      )
    end

    def render_receipt_error(error)
      @receipt = @order.goods_receipts.new(organization: current_organization)
      @receipt.errors.add(:base, error.message)
      @submitted_entries = params.fetch(:entries, {}).values.index_by { |entry| entry[:purchase_order_item_id].to_s }
      render :new, status: :unprocessable_content
    end

    def select_order
      orders = policy_scope(current_organization.purchase_orders).where(status: %w[ordered partially_received])
      @origins = orders.includes(:supplier, :branch, :purchase_order_items).order(created_at: :desc)
                       .select { |order| receivable_order?(order) }
      render :select_order
    end

    def receivable_order?(order)
      order.receivable? && order.branch.operationally_active? &&
        order.purchase_order_items.any? { |item| order.outstanding_quantity_for(item).positive? }
    end

    def actual_cost_params
      names = %i[actual_freight_amount actual_insurance_amount extra_expenses_amount additional_discount_amount]
      params.permit(*names).to_h.symbolize_keys.compact_blank
    end

    def receiving_entries
      params.fetch(:entries, {}).values.map(&:to_unsafe_h).reject do |entry|
        QUANTITY_FIELDS.all? do |field|
          zero_quantity?(entry[field])
        end
      end
    end

    def zero_quantity?(value)
      BigDecimal(value.to_s).zero?
    rescue ArgumentError
      false
    end

    def set_order
      @order = policy_scope(current_organization.purchase_orders).find(params[:purchase_order_id])
      authorize @order, action_name == 'index' ? :show? : :receive?
    end
  end
end
