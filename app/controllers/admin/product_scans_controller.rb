# frozen_string_literal: true

module Admin
  class ProductScansController < ApplicationController
    before_action :authenticate_user!
    rate_limit to: 45, within: 1.minute, by: -> { current_user.id }, with: -> { head :too_many_requests }

    def show
      authorize Product, :create?
      return head :forbidden unless current_organization

      code = params[:code].to_s.strip
      return head :unprocessable_content unless code.length.between?(1, 100)

      render json: scan_result(code)
    end

    private

    def scan_result(code)
      scope = current_organization.products.not_deleted
      barcode = ProductBarcode.where(product_id: scope, organization: current_organization, deleted_at: nil)
                              .includes(:product, :product_variant, :product_presentation)
                              .find_by('lower(value) = lower(?)', code)
      product = barcode&.product || scope.find_by('lower(barcode) = lower(?)', code)
      return existing_product(product, barcode) if product
      return Products::OpenFoodFacts.call(code, locale: I18n.locale) if params[:source] == 'open_food_facts'

      { state: 'unknown', external: Products::OpenFoodFacts::CODE.match?(code) }
    end

    def existing_product(product, barcode)
      return { state: 'existing' } unless policy(product).show? || policy(product).index?

      labels = [product.name, *option_labels(product, barcode), t("admin.products.statuses.#{product.status}")]
      { state: 'existing', label: labels.join(' · '), url: (admin_product_path(product) if policy(product).show?) }
    end

    def option_labels(product, barcode)
      [barcode&.product_variant, barcode&.product_presentation].compact.filter_map do |option|
        next unless option.product_id == product.id && option.organization_id == product.organization_id

        option.active? ? option.name : "#{option.name} (#{t('admin.products.statuses.inactive')})"
      end
    end
  end
end
