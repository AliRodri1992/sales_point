# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Supplier financial listing filters', type: :request do
  let(:organization) { create(:organization) }
  let(:supplier) { create(:supplier, organization:, name: 'Visible Supplier') }
  let(:user) { create(:user, :english) }

  before do
    create(:organization_membership, user:, organization:)
    create(:user_role, user:, system_role: create(:system_role, :system, code: 'administrator'))
    sign_in user
  end

  def page
    Nokogiri::HTML(response.body)
  end

  it 'filters invoices by reference and status' do
    SupplierInvoice.create!(
      organization:, supplier:, currency: supplier.currency, created_by: user,
      folio: 'FOLIO-SEARCH-483', issued_on: Date.current, received_on: Date.current,
      due_on: Date.current + 30.days, subtotal: 100, total: 100,
      discount: 0, tax_amount: 0, exchange_rate: 1
    )

    get admin_supplier_invoices_path, params: {
      q: 'SEARCH-483', status: 'draft', supplier_id: supplier.id, currency_id: supplier.currency.id
    }
    expect(response).to have_http_status(:ok)
    expect(page.css('[data-financial-table="invoices"] tbody tr').size).to eq(1)
    expect(page.text).to include('FOLIO-SEARCH-483')
    expect(page.at_css('[data-financial-pagination]')).to be_present
    expect(page.at_css('#supplier_invoices_sort')).to be_present
    expect(page.at_css('summary.delta-advanced-filter-trigger')).to be_present
    expect(page.at_css('.promotion-directory-title .promotion-help')).to be_present

    get admin_supplier_invoices_path, params: {
      q: 'SEARCH-483', sort: 'folio', direction: 'asc', per_page: 5, page: 2
    }
    clear_link = page.at_css('a.promotion-filter-clear')
    expect(clear_link['href']).to eq(admin_supplier_invoices_path(sort: 'folio', direction: 'asc', per_page: 5))

    get admin_supplier_invoices_path, params: {
      q: 'SEARCH-483', sort: 'javascript:alert(1)', direction: 'invalid', per_page: 'invalid'
    }
    expect(page.at_css('a.promotion-filter-clear')['href']).to eq(admin_supplier_invoices_path)

    get admin_supplier_invoices_path, params: { q: 'SEARCH-483', status: 'posted' }
    expect(page.css('[data-financial-table="invoices"] tbody tr')).to be_empty
    expect(page.at_css('[data-financial-pagination]')).to be_nil
    expect(page.at_css('select[name="status"] option[selected]')['value']).to eq('posted')
    expect(page.at_css('[data-directory-state="no_matches"]')).to be_present
    expect(page.at_css('#supplier_invoices_sort')).to be_nil
  end

  it 'searches payments by reference and supplier without disclosing a bank account' do
    SupplierPayment.create!(
      organization:, supplier:, currency: supplier.currency, created_by: user,
      paid_on: Date.current, amount: 90, reference: 'TRANSFER-UX-891'
    )

    get admin_supplier_payments_path, params: { q: 'TRANSFER-UX-891' }
    expect(response).to have_http_status(:ok)
    expect(page.css('[data-financial-table="payments"] tbody tr').size).to eq(1)

    get admin_supplier_payments_path, params: { q: 'nonexistent-value' }
    expect(page.css('[data-financial-table="payments"] tbody tr')).to be_empty
    expect(page.at_css('[data-financial-pagination]')).to be_nil
    expect(page.at_css("a[href='#{admin_supplier_payments_path}']")).to be_present
  end

  it 'shows currency codes and filters supplier credit notes' do
    SupplierCreditNote.create!(
      organization:, supplier:, currency: supplier.currency, created_by: user,
      issued_on: Date.current, total: 125, folio: 'CREDIT-UX-321'
    )
    get admin_supplier_credit_notes_path, params: { q: 'CREDIT-UX-321', status: 'draft' }

    expect(response).to have_http_status(:ok)
    expect(page.css('[data-financial-table="credits"] tbody tr').size).to eq(1)
    expect(page.text).to include('CREDIT-UX-321', supplier.currency.code)

    get admin_supplier_credit_notes_path, params: { q: 'CREDIT-UX-321', status: 'posted' }
    expect(page.css('[data-financial-table="credits"] tbody tr')).to be_empty
    expect(page.at_css('[data-financial-pagination]')).to be_nil
  end
  it 'uses the shared empty directory without ordering or pagination when no records exist' do
    %w[supplier_invoices supplier_payments supplier_credit_notes account_payables].each do |key|
      get public_send("admin_#{key}_path")
      expect(response).to have_http_status(:ok)
      expect(page.at_css('[data-directory-state="initial_empty"]')).to be_present
      expect(page.at_css('.promotion-directory-filters')).to be_nil
      expect(page.at_css("##{key}_sort")).to be_nil
      expect(page.at_css("##{key}_per_page")).to be_nil
    end
  end
end
