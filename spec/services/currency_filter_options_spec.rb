# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CurrencyFilterOptions do
  it 'combines active currencies with scoped historical references and counts' do
    active = create(:currency, symbol: '€')
    historical = create(:currency, active: false, symbol: '₩')
    unrelated = create(:currency, active: false)
    organization = create(:organization)
    create(:supplier, organization:, currency: historical)
    create(:supplier, currency: unrelated)

    choices = described_class.new(organization.suppliers).options(counts: true)
    data = choices.to_h { |label, id, attributes| [id, [label, attributes[:data]]] }

    expect(data.fetch(active.id).last).to eq(currency_symbol: '€', currency_count: 0)
    expect(data.fetch(historical.id).last).to eq(currency_symbol: '₩', currency_count: 1)
    expect(data).not_to have_key(unrelated.id)
  end
end
