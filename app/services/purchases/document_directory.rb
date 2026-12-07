# frozen_string_literal: true

module Purchases
  class DocumentDirectory
    FILTERS = {
      'PurchaseRequest' => %w[branch_id needed_on],
      'PurchaseQuotation' => %w[supplier_id currency_id valid_until],
      'GoodsReceipt' => %w[branch_id supplier_id received_at],
      'PurchaseReturn' => %w[reason created_on]
    }.freeze
    SORTS = {
      'PurchaseRequest' => { 'code' => 'purchase_requests.code', 'branch' => 'branches.name',
                             'status' => 'purchase_requests.status', 'needed_on' => 'purchase_requests.needed_on',
                             'created_at' => 'purchase_requests.created_at' },
      'PurchaseQuotation' => { 'code' => 'purchase_quotations.code', 'supplier' => 'suppliers.name',
                               'status' => 'purchase_quotations.status',
                               'valid_until' => 'purchase_quotations.valid_until',
                               'created_at' => 'purchase_quotations.created_at' },
      'GoodsReceipt' => { 'id' => 'goods_receipts.id', 'order_reference' => 'purchase_orders.code',
                          'branch' => 'branches.name', 'supplier' => 'suppliers.name',
                          'status' => 'goods_receipts.status',
                          'received_at' => 'goods_receipts.received_at', 'created_at' => 'goods_receipts.created_at' },
      'PurchaseReturn' => { 'id' => 'purchase_returns.id', 'order_reference' => 'purchase_orders.code',
                            'status' => 'purchase_returns.status', 'reason' => 'purchase_returns.reason',
                            'created_at' => 'purchase_returns.created_at' }
    }.freeze
    DATE_KEYS = %w[needed_on valid_until created_on received_at].freeze
    ASSOCIATIONS = { 'branch_id' => :branch, 'supplier_id' => :supplier }.freeze

    def initialize(scope, params)
      @scope = scope
      @params = params
    end

    def call
      sorted(filter_advanced(filter_status(search(@scope))))
    end

    def advanced_keys = FILTERS.fetch(@scope.klass.name)
    def sort_keys = SORTS.fetch(@scope.klass.name).keys
    def sort_key = @params[:sort].presence_in(sort_keys) || 'created_at'
    def direction = @params[:direction] == 'asc' ? 'asc' : 'desc'

    def query
      @params.slice('search', 'status', 'sort', 'direction', 'per_page', *advanced_keys)
             .select { |_key, value| value.is_a?(String) }
    end

    def active_keys
      advanced_keys.select { |key| filter_value(key).present? }
    end

    def choices(key)
      case key
      when 'reason' then reason_choices
      when 'currency_id' then CurrencyFilterOptions.new(@scope).options(counts: true)
      else reference_choices(key)
      end
    end

    private

    def reference_choices(key)
      if @scope.klass == GoodsReceipt && key == 'supplier_id'
        return @scope.reorder(nil).distinct.pluck('suppliers.name', 'suppliers.id').sort_by(&:first)
      end

      association = ASSOCIATIONS.fetch(key)
      table = @scope.klass.reflect_on_association(association).klass.table_name
      @scope.joins(association).reorder(nil).distinct.pluck("#{table}.name", "#{table}.id").sort_by(&:first)
    end

    def reason_choices
      PurchaseReturn.reasons.keys.map { |reason| [I18n.t("admin.purchases.reasons.#{reason}"), reason] }
    end

    def search(scope)
      term = @params[:search].to_s.strip.first(100)
      return scope if term.blank?

      pattern = "%#{scope.klass.sanitize_sql_like(term)}%"
      case scope.klass.name
      when 'GoodsReceipt'
        scope.where('CAST(goods_receipts.id AS TEXT) ILIKE :q OR purchase_orders.code ILIKE :q OR ' \
                    'branches.name ILIKE :q OR suppliers.name ILIKE :q', q: pattern)
      when 'PurchaseReturn'
        scope.where('CAST(purchase_returns.id AS TEXT) ILIKE :q OR purchase_orders.code ILIKE :q', q: pattern)
      when 'PurchaseRequest'
        scope.where('purchase_requests.code ILIKE :q OR branches.name ILIKE :q', q: pattern)
      when 'PurchaseQuotation'
        scope.where('purchase_quotations.code ILIKE :q OR suppliers.name ILIKE :q', q: pattern)
      end
    end

    def filter_status(scope)
      status = @params[:status].to_s
      scope.klass.statuses.key?(status) ? scope.where(status:) : scope
    end

    def filter_value(key)
      value = @params[key].to_s
      return parse_date(value) if DATE_KEYS.include?(key)
      return value.presence_in(PurchaseReturn.reasons.keys) if key == 'reason'

      value if value.match?(/\A[1-9]\d*\z/)
    end

    def parse_date(value)
      Date.iso8601(value) if value.match?(/\A\d{4}-\d{2}-\d{2}\z/)
    rescue ArgumentError
      nil
    end

    def filter_advanced(scope)
      active_keys.each do |key|
        value = filter_value(key)
        scope = case key
                when 'created_on' then scope.where(created_at: value.all_day)
                when 'received_at' then scope.where(received_at: value.all_day)
                when 'supplier_id' then filter_supplier(scope, value)
                else scope.where(key => value)
                end
      end
      scope
    end

    def filter_supplier(scope, value)
      return scope.where(purchase_orders: { supplier_id: value }) if @scope.klass == GoodsReceipt

      scope.where(supplier_id: value)
    end

    def sorted(scope)
      table, name = SORTS.fetch(@scope.klass.name).fetch(sort_key).split('.')
      column = Arel::Table.new(table)[name]
      ordering = direction == 'asc' ? column.asc : column.desc
      scope.reorder(ordering.nulls_last, id: :desc)
    end
  end
end
