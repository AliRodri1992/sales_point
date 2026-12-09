# frozen_string_literal: true

module FinancialListingFilters
  private

  def filter_financial_listing(scope, statuses:, reference_column:)
    @filter_query = params[:q].to_s.strip.first(100)
    @filter_status = statuses.include?(params[:status]) ? params[:status] : 'all'
    load_financial_filter_choices(scope)
    scope = apply_financial_search(scope, reference_column)
    scope = scope.where(status: @filter_status) unless @filter_status == 'all'
    apply_financial_references(scope)
  end

  def load_financial_filter_choices(scope)
    @financial_suppliers = scope.joins(:supplier).reorder(nil).distinct.pluck('suppliers.name', 'suppliers.id')
                                .sort_by(&:first)
    @financial_currencies = CurrencyFilterOptions.new(scope).options(counts: true)
  end

  def apply_financial_references(scope)
    %w[supplier_id currency_id].each do |key|
      value = params[key].to_s
      scope = scope.where(key => value) if value.match?(/\A[1-9]\d*\z/)
    end
    scope
  end

  def apply_financial_search(scope, reference_column)
    return scope if @filter_query.blank?

    search = "%#{ActiveRecord::Base.sanitize_sql_like(@filter_query)}%"
    reference = scope.klass.arel_table[reference_column].matches(search)
    supplier_name = Supplier.arel_table[:name].matches(search)
    scope.joins(:supplier).where(reference.or(supplier_name))
  end
end
