# frozen_string_literal: true

module Purchases
  class OrderDirectory
    REFERENCES = { 'supplier_id' => :supplier, 'branch_id' => :branch, 'currency_id' => :currency }.freeze
    SORTS = { 'code' => 'purchase_orders.code', 'supplier' => 'suppliers.name', 'branch' => 'branches.name',
              'status' => 'purchase_orders.status', 'expected_on' => 'purchase_orders.expected_on',
              'created_at' => 'purchase_orders.created_at' }.freeze
    PARAMETERS = (%w[search status sort direction per_page] + REFERENCES.keys).freeze

    def initialize(scope, params)
      @scope = scope
      @params = params
    end

    def call
      scope = filter_references(filter_status(search(@scope)))
      column = SORTS.fetch(@params['sort'], SORTS.fetch('created_at'))
      direction = @params['direction'] == 'asc' ? 'ASC' : 'DESC'
      scope.joins(:supplier, :branch).reorder(Arel.sql("#{column} #{direction} NULLS LAST"), id: :desc)
    end

    def choices
      REFERENCES.transform_values do |reference|
        next CurrencyFilterOptions.new(@scope).options(counts: true) if reference == :currency

        table = @scope.klass.reflect_on_association(reference).klass.table_name
        @scope.joins(reference).reorder(nil).distinct.pluck("#{table}.name", "#{table}.id").sort_by(&:first)
      end
    end

    private

    def search(scope)
      term = @params['search'].to_s.strip.first(100)
      return scope if term.blank?

      pattern = "%#{PurchaseOrder.sanitize_sql_like(term)}%"
      scope.joins(:supplier, :branch).where(
        'purchase_orders.code ILIKE :q OR suppliers.name ILIKE :q OR branches.name ILIKE :q', q: pattern
      )
    end

    def filter_status(scope)
      status = @params['status']
      PurchaseOrder.statuses.key?(status) ? scope.where(status:) : scope
    end

    def filter_references(scope)
      REFERENCES.each_key do |key|
        value = @params[key].to_s
        scope = scope.where(key => value.to_i) if value.match?(/\A[1-9]\d*\z/)
      end
      scope
    end
  end
end
