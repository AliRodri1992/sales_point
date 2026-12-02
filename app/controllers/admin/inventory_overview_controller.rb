# frozen_string_literal: true

module Admin
  class InventoryOverviewController < ApplicationController
    include TableListingPagination

    layout 'admin_dashboard'
    before_action :authenticate_user!

    FILTERS = %w[search branch_id status tracking sort direction].freeze
    SORTS = %w[product branch stock stock_asc stock_desc updated].freeze

    def index
      authorize Inventory, :index?
      load_branches
      load_filters

      scope = base_scope
      @unfiltered_count = scope.count
      @summary = Inventories::Directory.summary(scope)
      @inventories = paginate_table_listing(
        ordered(filtered(scope)).includes(:branch, :product), table_key: 'inventories'
      )
    end

    private

    def load_branches
      @branches = current_organization.branches.not_deleted.order(:name)
      return if current_user.admin?

      roles = InventoryPolicy.permitted_roles(current_user, current_organization, InventoryPolicy::READ_KEYS)
      return if roles.exists?(branch_id: nil)

      @branches = @branches.where(id: roles.where.not(branch_id: nil).select(:branch_id))
    end

    def load_filters
      @filters = FILTERS.index_with { |key| params[key].to_s.strip }
      @filters['search'] = @filters['search'].first(120)
      @filters['branch_id'] = '' unless @branches.exists?(id: @filters['branch_id'])
      normalize_filter_options
    end

    def normalize_filter_options
      @filters['status'] = '' unless Inventories::Directory::STOCK_STATUSES.include?(@filters['status'])
      @filters['tracking'] = '' unless Inventories::Directory::TRACKING_MODES.include?(@filters['tracking'])
      @filters['sort'] = 'product' unless SORTS.include?(@filters['sort'])
      @filters['direction'] = Inventories::Directory.sort_direction(@filters['sort'], @filters['direction'])
    end

    def base_scope
      policy_scope(current_organization.inventories)
        .joins(:branch, :product)
        .where(branches: { deleted_at: nil }, products: { deleted_at: nil })
    end

    def filtered(scope)
      records = Inventories::Directory.filter(scope, @filters)
      return records if @filters['branch_id'].blank?

      records.where(branch_id: @filters['branch_id'])
    end

    def ordered(scope)
      Inventories::Directory.order(scope, @filters, include_branch: true)
    end
  end
end
