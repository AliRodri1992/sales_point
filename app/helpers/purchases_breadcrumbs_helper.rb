# frozen_string_literal: true

module PurchasesBreadcrumbsHelper
  def purchase_order_breadcrumb_items
    purchase_breadcrumb_items('orders', admin_purchase_orders_path, 'order', 'new_order')
  end

  def purchase_request_breadcrumb_items
    purchase_breadcrumb_items('requests', admin_purchase_requests_path, 'request', 'new_request')
  end

  def purchase_quotation_breadcrumb_items
    purchase_breadcrumb_items('quotations', admin_purchase_quotations_path, 'quotation', 'new_quotation')
  end

  def purchase_return_breadcrumb_items
    purchase_breadcrumb_items('returns', admin_purchase_returns_path, 'return', 'new_return')
  end

  def goods_receipt_breadcrumb_items
    base = { label: t('admin.purchases.receipts'), path: admin_goods_receipts_path }
    return [base.except(:path)] if params[:action] == 'index' && params[:purchase_order_id].blank?

    [base, { label: goods_receipt_breadcrumb_label }]
  end

  private

  def goods_receipt_breadcrumb_label
    receipt = controller.view_assigns['receipt']
    return "##{receipt.id}" if receipt&.persisted?
    return t('admin.purchases.new_receipt') if params[:action].in?(%w[new create])

    controller.view_assigns['order']&.code || t('admin.purchases.receipts')
  end

  def purchase_breadcrumb_items(section, path, record_name, new_key)
    base = { label: t("admin.purchases.#{section}"), path: }
    return [base.except(:path)] if params[:action] == 'index'

    record = controller.view_assigns[record_name]
    detail = record_breadcrumb_label(record, section)
    label = case params[:action]
            when 'new', 'create' then t("admin.purchases.#{new_key}")
            when 'edit', 'update' then t('admin.purchases.edit')
            else detail
            end

    [base, { label: }]
  end

  def record_breadcrumb_label(record, section)
    return t("admin.purchases.#{section}") unless record&.persisted?

    record.respond_to?(:code) ? record.code : "##{record.id}"
  end
end
