# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SidebarHelper, type: :helper do
  it 'renders a reusable SVG icon with its stable navigation identifier' do
    markup = helper.sidebar_navigation_icon(:dashboard, class_name: 'size-5')
    icon = Nokogiri::HTML.fragment(markup).at_css('svg')

    expect(icon).to be_present
    expect(icon['data-sidebar-icon']).to eq('dashboard')
    expect(icon['aria-hidden']).to eq('true')
    expect(icon['class']).to include('size-5')
  end

  it 'preserves a stable identifier for an existing navigation item' do
    markup = helper.sidebar_navigation_icon(:account_payables, identifier: 'accounts-payable')
    svg = Nokogiri::HTML.fragment(markup).at_css('svg')

    expect(svg['data-sidebar-icon']).to eq('accounts-payable')
    expect(svg['aria-hidden']).to eq('true')
  end

  it 'uses exactly the same SVG artwork for empty states and sidebar navigation' do
    %i[products categories languages units_of_measure promotions users price_lists].each do |module_name|
      sidebar = Nokogiri::HTML.fragment(helper.sidebar_navigation_icon(module_name))
      empty = Nokogiri::HTML.fragment(helper.sidebar_empty_state_icon(module_name))

      expect(empty.at_css('svg')['data-sidebar-icon']).to eq(module_name.to_s.dasherize)
      expect(empty.at_css('svg').inner_html).to eq(sidebar.at_css('svg').inner_html)
    end
  end

  it 'rejects unknown icon identifiers rather than silently showing the wrong symbol' do
    expect { helper.sidebar_navigation_icon(:unknown_module) }.to raise_error(KeyError)
  end
end
