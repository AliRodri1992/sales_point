# frozen_string_literal: true

module Purchases
  class DocumentDirectory
    def initialize(scope, params)
      @scope = scope
      @params = params
    end

    def call
      filter_advanced(filter_status(search(@scope)))
    end

    def advanced_key
      case @scope.klass.name
      when 'PurchaseRequest' then 'branch_id'
      when 'PurchaseQuotation' then 'supplier_id'
      when 'PurchaseReturn' then 'reason'
      end
    end

    def choices
      return reason_choices if advanced_key == 'reason'

      association = advanced_key.delete_suffix('_id').to_sym
      table = @scope.klass.reflect_on_association(association).klass.table_name
      @scope.joins(association).reorder(nil).distinct.pluck("#{table}.name", "#{table}.id").sort_by(&:first)
    end

    def advanced_active?
      value = @params[advanced_key].to_s
      advanced_key == 'reason' ? PurchaseReturn.reasons.key?(value) : value.match?(/\A[1-9]\d*\z/)
    end

    private

    def reason_choices
      PurchaseReturn.reasons.keys.map { |reason| [I18n.t("admin.purchases.reasons.#{reason}"), reason] }
    end

    def search(scope)
      term = @params[:search].to_s.strip.first(100)
      return scope if term.blank?

      pattern = "%#{scope.klass.sanitize_sql_like(term)}%"
      if scope.klass == PurchaseReturn
        scope.joins(goods_receipt: :purchase_order).where(
          'CAST(purchase_returns.id AS TEXT) ILIKE :q OR purchase_orders.code ILIKE :q', q: pattern
        )
      else
        scope.where('code ILIKE ?', pattern)
      end
    end

    def filter_status(scope)
      status = @params[:status].to_s
      scope.klass.statuses.key?(status) ? scope.where(status:) : scope
    end

    def filter_advanced(scope)
      return scope unless advanced_active?

      scope.where(advanced_key => @params[advanced_key])
    end
  end
end
