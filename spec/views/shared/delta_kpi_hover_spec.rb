# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Shared KPI hover parity' do
  let(:kpi_views) do
    {
      'app/views/admin/languages/_metrics.html.erb' => 1,
      'app/views/admin/branches/_overview.html.erb' => 1,
      'app/views/system_roles/index.html.erb' => 1,
      'app/views/admin/suppliers/index.html.erb' => 4,
      'app/views/admin/demo_requests/index.html.erb' => 1,
      'app/views/admin/clients/_stats.html.erb' => 3,
      'app/views/admin/account_payables/index.html.erb' => 2,
      'app/views/admin/inventory_overview/index.html.erb' => 1,
      'app/views/admin/promotions/_metrics.html.erb' => 1,
      'app/views/admin/units_of_measure/_stats.html.erb' => 4
    }
  end

  it 'applies the same hover class to all KPI cards in the requested dashboards' do
    kpi_views.each do |path, card_count|
      content = Rails.root.join(path).read
      expect(content.scan('delta-kpi-hover').size).to eq(card_count), path
    end
  end

  it 'uses the exact Languages border and background colors in the shared CSS' do
    styles = Rails.root.join('app/assets/stylesheets/components/catalog_workspace.css').read
    expect(styles).to include('.delta-kpi-hover.delta-kpi-hover:is(:hover, :focus-visible)')
    expect(styles).to include('border-color: #34d399;', 'background-color: #f7fefb;')
    expect(styles).to include('@media (prefers-reduced-motion: reduce)')
  end

  it 'preserves the existing selected KPI indicator in Languages' do
    styles = Rails.root.join('app/assets/stylesheets/components/languages_workspace.css').read
    expect(styles).to include('.languages-metric[aria-current="true"]')
    expect(styles).to include('box-shadow: inset 0 0 0 1px #34d399;')
  end
end
