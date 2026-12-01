# frozen_string_literal: true

module Admin
  class TaxesController < ApplicationController
    layout 'admin_dashboard'
    before_action :authenticate_user!
    include CatalogAuthorization
    include CatalogNavigation

    before_action :require_organization
    before_action :set_tax, only: %i[show edit update destroy]
    helper_method :tax_filters

    def index
      scope = current_organization.taxes
      @unfiltered_count = scope.count
      query = TaxesQuery.new(scope, tax_filters)
      filtered = query.call
      @total_count = filtered.count
      set_pagination
      @records = query.sorted(filtered).includes(:country, :sat_tax)
                      .limit(@per_page).offset((@current_page - 1) * @per_page)
    end

    def show; end

    def new
      @tax = current_organization.taxes.build(tax_type: nil, factor_type: nil, price_included: nil, status: nil)
    end

    def edit; end

    def create
      @tax = current_organization.taxes.build(tax_params)
      save_tax(:new, :created)
    end

    def update
      @tax.assign_attributes(tax_params)
      save_tax(:edit, :updated)
    end

    def destroy
      @tax.destroy!
      redirect_to catalog_back_path(Tax), status: :see_other, flash: { swal_message: t('admin.taxes.deleted') }
    rescue ActiveRecord::DeleteRestrictionError, ActiveRecord::RecordNotDestroyed
      redirect_to catalog_back_path(Tax), status: :see_other,
                                          flash: { swal_message: t('admin.taxes.in_use'), swal_icon: 'warning' }
    end

    private

    def set_pagination
      @per_page = table_page_size_for('taxes')
      @total_pages = [(@total_count.to_f / @per_page).ceil, 1].max
      @current_page = params[:page].to_s.to_i.clamp(1, @total_pages)
    end

    def require_organization
      head :forbidden unless current_organization
    end

    def set_tax
      @tax = current_organization.taxes.find(params[:id])
    end

    def tax_filters
      params.permit(*TaxesQuery::FILTERS, :sort, :direction, :per_page).to_h
            .select { |_, value| value.is_a?(String) && value.present? }.symbolize_keys
    end

    def tax_params
      params.expect(tax: %i[code name description country_id sat_tax_id sat_tax_rate_id tax_type factor_type
                            rate price_included priority valid_from valid_to status])
    end

    def save_tax(template, action)
      unless @tax.save
        render template, status: :unprocessable_content
        return
      end

      return if redirect_without_catalog_listing(@tax, action)

      redirect_to admin_taxes_path, status: :see_other, flash: { swal_message: t("admin.taxes.#{action}") }
    end
  end
end
