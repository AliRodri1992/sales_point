# frozen_string_literal: true

module CatalogPageTitleHelper
  CATALOG_TITLE_KEYS = {
    'admin/taxes' => 'admin.taxes.title',
    'admin/categories' => 'admin.categories.index.title',
    'admin/languages' => 'admin.languages.index.title',
    'admin/products' => 'admin.products.index.title',
    'admin/units_of_measure' => 'admin.units_of_measure.index.title'
  }.freeze

  # Keep browser tabs stable across a module's index, detail and editor pages.
  # Catalogs, Commercial, Configuration and Purchasing share this convention
  # without duplicating prefixes from individual view titles.
  SECTION_TITLE_KEYS = {
    'admin/clients' => 'admin.clients.index.title',
    'admin/suppliers' => 'admin.suppliers.index.title',
    'admin/supplier_contacts' => 'admin.suppliers.index.title',
    'admin/supplier_addresses' => 'admin.suppliers.index.title',
    'admin/supplier_bank_accounts' => 'admin.suppliers.index.title',
    'admin/supplier_products' => 'admin.suppliers.index.title',
    'admin/supplier_schedules' => 'admin.suppliers.index.title',
    'admin/inventory_overview' => 'admin.inventory.overview_title',
    'admin/inventories' => 'admin.inventory.overview_title',
    'admin/inventory_lots' => 'admin.purchases.lot_traceability',
    'admin/demo_requests' => 'admin.demo_requests.index.title',
    'admin/account_payables' => 'admin.accounts_payable.breadcrumbs.payables',
    'admin/supplier_invoices' => 'admin.accounts_payable.breadcrumbs.invoices',
    'admin/supplier_payments' => 'admin.accounts_payable.breadcrumbs.payments',
    'admin/supplier_credit_notes' => 'admin.accounts_payable.breadcrumbs.credits',
    'admin/incidents' => 'incidents.group',
    'admin/purchase_requests' => 'admin.purchases.requests',
    'admin/purchase_quotations' => 'admin.purchases.quotations',
    'admin/purchase_orders' => 'admin.purchases.orders',
    'admin/goods_receipts' => 'admin.purchases.receipts',
    'admin/purchase_returns' => 'admin.purchases.returns',
    'admin/price_lists' => 'admin.catalog_design.price_lists',
    'admin/promotions' => 'admin.catalog_design.promotions',
    'admin/general_settings' => 'admin.general_settings.title',
    'system_roles' => 'admin.system_roles.index.title',
    'admin/branches' => 'admin.branches.index.title',
    'admin/users' => 'admin.users.index.title',
    'admin/user_invitations' => 'admin.users.index.title',
    'admin/user_restorations' => 'admin.users.index.title',
    'admin/user_statuses' => 'admin.users.index.title',
    'admin/email_templates' => 'admin.email_templates.title',
    'admin/email_branding_settings' => 'admin.email_templates.title',
    'admin/email_sender_settings' => 'admin.email_templates.title'
  }.freeze

  def catalog_module_page_title
    key = CATALOG_TITLE_KEYS[controller_path] || SECTION_TITLE_KEYS[controller_path]
    "Delta POS | #{t(key)}" if key
  end
end
