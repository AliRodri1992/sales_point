# frozen_string_literal: true

module Admin
  class AccountPayablesController < ApplicationController
    include FinancialAccess

    def index
      authorize current_organization.account_payables.new, :index?
      load_supplier_filter
      scope = scoped_payables
      load_financial_overview(scope)
      paginate_financial_records(scope)
    end

    def load_financial_overview(scope)
      open = scope.with_positive_balance
      @open_count = open.count
      @currency_balances = Suppliers::PayablesCurrencySummary.new(open).call
    end

    def paginate_financial_records(scope)
      @total_payables = scope.count
      @total_count = @total_payables
      @per_page = table_page_size_for('account_payables')
      @pages = [(@total_payables.to_f / @per_page).ceil, 1].max
      @page = params[:page].to_i.clamp(1, @pages)
      records = scope.with_precomputed_allocations.includes(:supplier, supplier_invoice: :currency)
      @payables = ordered_payables(records).limit(@per_page).offset((@page - 1) * @per_page)
    end

    def ordered_payables(scope)
      sort = params[:sort].presence_in(%w[due_on created_at]) || 'due_on'
      direction = params[:direction] == 'desc' ? :desc : :asc
      scope.order(sort => direction, id: :asc)
    end

    def load_supplier_filter
      return if params[:supplier_id].blank?

      @supplier = current_organization.suppliers.not_deleted.find(params[:supplier_id])
    end

    def scoped_payables
      scope = policy_scope(current_organization.account_payables)
      @unfiltered_count = scope.count
      @payable_suppliers = current_organization.suppliers.not_deleted.where(id: scope.select(:supplier_id))
                                               .order(:name).pluck(:name, :id)
      scope = scope.where(supplier_id: @supplier.id) if @supplier
      search_payables(scope)
    end

    def search_payables(scope)
      query = params[:q].to_s.strip.first(100)
      return scope if query.blank?

      pattern = "%#{AccountPayable.sanitize_sql_like(query)}%"
      scope.joins(:supplier, :supplier_invoice)
           .where('suppliers.name ILIKE :q OR supplier_invoices.folio ILIKE :q', q: pattern)
    end

    def show
      @payable = policy_scope(current_organization.account_payables)
                 .includes(:supplier, :supplier_invoice)
                 .includes(supplier_payment_allocations: :supplier_payment)
                 .includes(supplier_credit_allocations: :supplier_credit_note).find(params[:id])
      authorize @payable
    end

    private :search_payables
  end
end
