# frozen_string_literal: true

module Admin
  class InventoryLotsController < ApplicationController
    include TableListingPagination

    layout 'admin_dashboard'
    before_action :authenticate_user!

    def index
      return head :forbidden unless current_organization

      @branch = current_organization.branches.not_deleted.find(params[:branch_id])
      @inventory = policy_scope(@branch.inventories).find(params[:inventory_id])
      authorize @inventory, :show?
      load_directory
    end

    private

    def load_directory
      scope = @inventory.inventory_lots
      @unfiltered_count = scope.count
      filtered = filter_lots(scope).includes(:inventory_serials, :goods_receipt_item)
      @lots = paginate_table_listing(ordered_lots(filtered), table_key: 'inventory_lots')
    end

    def ordered_lots(scope)
      column = params[:sort].presence_in(%w[expires_on code quantity created_at]) || 'expires_on'
      direction = params[:direction] == 'desc' ? :desc : :asc
      ordering = InventoryLot.arel_table[column].public_send(direction).nulls_last
      scope.order(ordering, :id)
    end

    def filter_lots(scope)
      scope = search_lots(scope)
      scope = filter_lot_status(scope)
      date = Date.iso8601(params[:expires_on].to_s) if params[:expires_on].present?
      date ? scope.where(expires_on: date) : scope
    rescue ArgumentError
      scope
    end

    def search_lots(scope)
      term = params[:search].to_s.strip.first(100)
      return scope if term.blank?

      pattern = "%#{InventoryLot.sanitize_sql_like(term)}%"
      serials = InventorySerial.where(organization: current_organization)
                               .where('serial_number ILIKE ?', pattern).select(:inventory_lot_id)
      scope.where('code ILIKE ?', pattern).or(scope.where(id: serials))
    end

    def filter_lot_status(scope)
      status = params[:status]
      return scope unless InventoryLot.statuses.key?(status)
      return scope.where(status: 'expired').or(scope.where('expires_on < ?', Date.current)) if status == 'expired'

      scope.where(status:).where('expires_on IS NULL OR expires_on >= ?', Date.current)
    end
  end
end
