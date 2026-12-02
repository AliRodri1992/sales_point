# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CatalogDirectoryState do
  it 'hides filters, sorting and pagination for an initially empty scope' do
    state = described_class.new(unfiltered_count: 0, total_count: 0)

    expect(state.state).to eq(:initial_empty)
    expect(state).to be_initial_empty
    expect(state).not_to be_filters_visible
    expect(state).not_to be_sort_visible
    expect(state).not_to be_pagination_visible
  end

  it 'keeps filters available when the authorized scope has no matching records' do
    state = described_class.new(unfiltered_count: 12, total_count: 0)

    expect(state).to be_no_matches
    expect(state).to be_filters_visible
    expect(state).not_to be_sort_visible
    expect(state).not_to be_pagination_visible
  end

  it 'displays all directory controls when results exist' do
    state = described_class.new(unfiltered_count: 12, total_count: 3)

    expect(state.state).to eq(:results)
    expect(state).to be_filters_visible
    expect(state).to be_sort_visible
    expect(state).to be_pagination_visible
    expect(state).not_to be_empty
  end
end
