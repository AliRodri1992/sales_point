# frozen_string_literal: true

module Admin
  class PurchaseReturnsController < ApplicationController
    include PurchasesAccess
    include TableListingPagination

    def index
      authorize PurchaseReturn.new(organization: current_organization), :index?
      scope = policy_scope(current_organization.purchase_returns).joins(goods_receipt: :purchase_order)
      @unfiltered_count = scope.count
      @document_directory = Purchases::DocumentDirectory.new(scope, request.query_parameters.with_indifferent_access)
      filtered = @document_directory.call.includes(goods_receipt: :purchase_order)
      @returns = paginate_table_listing(filtered, table_key: 'purchase_returns')
    end

    def show
      @return = policy_scope(current_organization.purchase_returns).find(params[:id])
      authorize @return
    end

    def new
      authorize PurchaseReturn.new(organization: current_organization), :create?
      return select_receipt if params[:goods_receipt_id].blank?

      build_return
      authorize @return
    end

    def create
      build_return
      authorize @return
      @return.assign_attributes(return_params)
      if valid_return_quantities? && @return.save
        redirect_to admin_purchase_return_path(@return)
      else
        render :new, status: :unprocessable_content
      end
    end

    def process_return
      @return = policy_scope(current_organization.purchase_returns).find(params[:id])
      authorize @return, :process?
      Purchases::ProcessReturn.call(purchase_return: @return, user: current_user)
      Purchases::Notify.call(record: @return, action: 'return_processed', user: current_user)
      redirect_to admin_purchase_return_path(@return)
    rescue ArgumentError, ActiveRecord::RecordInvalid => e
      reject_purchase(e, admin_purchase_return_path(@return))
    end

    private

    def build_return
      @receipt = policy_scope(current_organization.goods_receipts).posted.find(params[:goods_receipt_id])
      @return = PurchaseReturn.new(organization: current_organization, goods_receipt: @receipt,
                                   requested_by: current_user)
      @availability = Purchases::ReturnAvailability.new(@receipt)
    end

    def select_receipt
      scope = policy_scope(current_organization.goods_receipts).posted
      @origins = scope.joins(goods_receipt_items: :inventory_lots)
                      .where(inventory_lots: { status: %w[available quarantined] })
                      .where('inventory_lots.quantity > 0').distinct.includes(:branch, purchase_order: :supplier)
                      .order(received_at: :desc).select { |receipt| Purchases::ReturnAvailability.new(receipt).eligible? }
      render :select_receipt
    end

    def valid_return_quantities?
      return true if @availability.valid_lines?(@return.purchase_return_items)

      @return.errors.add(:base, I18n.t('admin.purchases.document_ui.invalid_return'))
      false
    end

    # Nested fields_for uses numeric-indexed hashes; preserve those attributes.
    def return_params
      # rubocop:disable-next Rails/StrongParametersExpect
      params.require(:purchase_return).permit(
        :reason, :notes,
        purchase_return_items_attributes: %i[goods_receipt_item_id quantity stock_disposition notes]
      )
    end
  end
end
