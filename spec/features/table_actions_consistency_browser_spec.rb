# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Shared directory action alignment', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:organization) { create(:organization) }
  let(:role) { create(:system_role, :system, code: 'administrator') }
  let(:administrator) { create(:user, :english, system_roles: [role]) }

  before do
    create(:organization_membership, user: administrator, organization:)
    Warden.test_mode!
    login_as(administrator, scope: :user)
    create(:product, organization:)
    create(:category, organization:)
    create(:unit_of_measure, organization:)
    create(:client, organization:)
    create(:supplier, organization:)
    create(:branch, organization:)
    create(:language, code: 'fr', name: 'French', flag_iso: 'fr')
  end

  after do
    page.current_window.resize_to(1400, 900)
    Warden.test_reset!
  end

  scenario 'shows localized actions on hover and keyboard focus, but not in Roles and permissions' do
    visit admin_products_path
    view_action = find('table tbody a.delta-table-action', match: :first)
    expected_label = view_action['data-tooltip']
    expect(expected_label).to be_present

    view_action.hover
    expect(page).to have_css('#delta-action-tooltip[role="tooltip"]', text: expected_label, visible: true)
    expect(view_action['aria-describedby']).to include('delta-action-tooltip')

    page.execute_script("document.querySelector('table tbody a.delta-table-action').blur()")
    page.execute_script("document.querySelector('table tbody a.delta-table-action').focus()")
    expect(page).to have_css('#delta-action-tooltip', text: expected_label, visible: true)
    described_by = page.evaluate_script("document.activeElement.getAttribute('aria-describedby')")
    expect(described_by).to include('delta-action-tooltip')

    %i[categories units_of_measure clients suppliers branches languages users].each do |directory|
      visit public_send("admin_#{directory}_path")
      page.execute_script("document.querySelector('table tbody a.delta-table-action').focus({ preventScroll: true })")
      expected = find('table tbody a.delta-table-action', match: :first)['data-tooltip']
      expect(expected).to be_present
      expect(page).to have_css('#delta-action-tooltip[role="tooltip"]', text: expected, visible: true)
    end

    visit system_roles_path
    page.execute_script(<<~JS)
      const node = document.createElement('button')
      node.className = 'delta-table-action'
      node.dataset.tooltip = 'Do not display in roles'
      document.querySelector('.role-directory-workspace').appendChild(node)
      node.focus()
    JS
    expect(page).to have_no_css('#delta-action-tooltip', visible: true)
  end

  %i[products categories units_of_measure clients suppliers branches languages users].each do |directory|
    scenario "centers and sizes the action controls in #{directory}" do
      page.current_window.resize_to(1440, 900)
      visit public_send("admin_#{directory}_path")
      expect(page).to have_css('table tbody .delta-table-actions')
      expect(page).to have_css('table thead th.delta-table-actions-heading')
      expect(page.evaluate_script(<<~JS)).to be(true)
        (() => {
          const visible = node => node.getClientRects().length > 0
          const groups = Array.from(document.querySelectorAll('table tbody .delta-table-actions')).filter(visible)
          const headings = Array.from(document.querySelectorAll('th.delta-table-actions-heading')).filter(visible)
          return headings.length > 0 && groups.length > 0 &&
            headings.every(heading => getComputedStyle(heading).textAlign === 'center') &&
            groups.every(group => {
              const controls = Array.from(group.querySelectorAll('.delta-table-action')).filter(visible)
              if (getComputedStyle(group).justifyContent !== 'center' || controls.length === 0) return false
              const bounds = controls.map(control => control.getBoundingClientRect())
              const cell = group.closest('td').getBoundingClientRect()
              const center = (Math.min(...bounds.map(rect => rect.left)) + Math.max(...bounds.map(rect => rect.right))) / 2
              return Math.abs(center - (cell.left + cell.width / 2)) <= 2 &&
                bounds.every(rect => Math.abs(rect.width - 44) <= 1 && Math.abs(rect.height - 44) <= 1)
            })
        })()
      JS
    end
  end
end
