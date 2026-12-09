# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Demo request administrative navigation', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:platform) { create(:organization) }
  let(:admin) { create(:user, :english) }
  let!(:lead) { create(:demo_request, name: 'Responsive Prospect') }

  before do
    create(:organization_membership, organization: platform, user: admin, account_status: :active)
    create(:user_role, organization: platform, user: admin,
                       system_role: create(:system_role, :system, code: 'administrator'))
    allow(DemoRequests::Access).to receive(:organization).and_return(platform)
    Warden.test_mode!
    login_as(admin, scope: :user)
  end

  after { Warden.test_reset! }

  [1400, 390].each do |width|
    scenario "opens detail and restores directory filters at #{width}px" do
      page.current_window.resize_to(width, 900)
      visit admin_demo_requests_path(search: lead.name)
      expect(page).to have_text(lead.name)

      within('#demo_requests_list') do
        find("a[href^='#{admin_demo_request_path(lead)}'][data-turbo-frame='_top']", match: :first).click
      end

      expect(page).to have_current_path(/#{Regexp.escape(admin_demo_request_path(lead))}/)
      expect(page).to have_css('[data-controller="demo-workflow"]')
      expect(page).to have_no_css('turbo-frame#demo_requests_list')
      find("a[href^='#{admin_demo_requests_path}?']", match: :first).click
      expect(page).to have_current_path(/search=Responsive/)
      expect(page).to have_text(lead.name)
    end
  end
end
