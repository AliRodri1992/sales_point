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
