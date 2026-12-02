# frozen_string_literal: true

module Inventories
  class Directory
    STOCK_STATUSES = %w[out low available].freeze
    TRACKING_MODES = %w[none lot serial].freeze

    LOW_STOCK_SQL = 'inventories.stock > 0 AND inventories.min_stock > 0 ' \
                    'AND inventories.stock <= inventories.min_stock'
    AVAILABLE_STOCK_SQL = 'inventories.stock > 0 AND ' \
                          '(inventories.min_stock = 0 OR inventories.stock > inventories.min_stock)'

    SEARCH_SQL = [
      'LOWER(products.name) LIKE :query',
      'LOWER(products.code) LIKE :query',
      "LOWER(COALESCE(products.sku, '')) LIKE :query",
      "LOWER(COALESCE(products.barcode, '')) LIKE :query"
    ].join(' OR ').freeze

    def self.sort_direction(sort, direction)
      return direction if %w[asc desc].include?(direction)

      %w[stock_desc updated].include?(sort) ? 'desc' : 'asc'
    end

    def self.order(scope, filters, include_branch: false)
      direction = sort_direction(filters['sort'], filters['direction']).upcase
      columns = case filters['sort']
                when 'stock', 'stock_asc', 'stock_desc' then ["inventories.stock #{direction}", 'products.name ASC']
                when 'updated' then ["inventories.updated_at #{direction}"]
                when 'branch' then include_branch ? ["branches.name #{direction}", 'products.name ASC'] : ["products.name #{direction}"]
                else ["products.name #{direction}"]
                end
      columns << 'branches.name ASC' if include_branch && filters['sort'] == 'product'
      columns << 'inventories.id ASC'
      scope.order(Arel.sql(columns.join(', ')))
    end

    def self.summary(scope)
      {
        records: scope.count,
        stock: scope.sum(:stock),
        out: scope.where(stock: 0).count,
        low: scope.where(LOW_STOCK_SQL).count
      }
    end

    def self.filter(scope, filters)
      scope = search(scope, filters['search']) if filters['search'].present?
      scope = scope.where(products: { tracking_mode: filters['tracking'] }) if filters['tracking'].present?
      filter_stock_status(scope, filters['status'])
    end

    def self.search(scope, term)
      query = "%#{Product.sanitize_sql_like(term.downcase)}%"
      scope.where(SEARCH_SQL, query:)
    end

    def self.filter_stock_status(scope, status)
      case status
      when 'out' then scope.where(stock: 0)
      when 'low' then scope.where(LOW_STOCK_SQL)
      when 'available' then scope.where(AVAILABLE_STOCK_SQL)
      else scope
      end
    end
  end
end
