# frozen_string_literal: true

module TaxBreadcrumbsHelper
  private

  def tax_breadcrumb_items
    items = [{ label: t('admin.taxes.title'), path: admin_taxes_path }]
    record = controller.view_assigns['tax']
    items << { label: record&.name.presence || t('admin.taxes.new') } unless action_name == 'index'
    items
  end
end
