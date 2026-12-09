# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin demo requests', type: :request do
  let(:admin) { create(:user) }
  let(:platform) { create(:organization) }
  let(:demo_request) { create(:demo_request) }

  before do
    create(:organization_membership, user: admin, organization: platform, account_status: :active)
    allow(DemoRequests::Access).to receive(:organization).and_return(platform)
    role = create(:system_role, :system, code: 'administrator')
    create(:user_role, user: admin, organization: platform, system_role: role)
    sign_in admin
  end

  describe 'GET /admin/demo_requests' do
    it 'lists demo requests' do
      demo_request

      get admin_demo_requests_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(demo_request.name, demo_request.company)
    end

    it 'uses the shared advanced trigger and retains the follow-up criterion' do
      demo_request
      get admin_demo_requests_path, params: { follow_up: 'upcoming' }

      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('#demo-filters-title').text).to eq(
        I18n.t('admin.catalog_directory.search_filters_title')
      )
      trigger = document.at_css('summary.delta-advanced-filter-trigger[aria-controls="demo-advanced-fields"]')
      expect(trigger.at_css('.products-filters__advanced-symbol svg')).to be_present
      expect(trigger.parent['open']).to be_present
      expect(trigger.at_css('.products-filters__advanced-count').text).to eq('1')
      selected = document.at_css('#demo-advanced-fields select[name="follow_up"] option[selected]')
      expect(selected.attribute('value').value)
        .to eq('upcoming')
    end

    it 'retains the shared directory and recovery controls across filtering' do
      demo_request
      get admin_demo_requests_path, params: { sort: 'name', direction: 'asc', per_page: 5 }

      document = Nokogiri::HTML(response.body)
      expect(document.at_css('#demo_requests_sort')).to be_present
      expect(document.at_css('.promotion-directory-title .promotion-help')).to be_present
      expect(document.at_css('#demo_requests_per_page')).to be_present

      get admin_demo_requests_path, params: { search: 'nonexistent-demo-reference' }
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('[data-directory-state="no_matches"]')).to be_present
      expect(document.at_css('.promotion-directory-filters')).to be_present
      expect(document.at_css('#demo_requests_sort')).to be_nil
      expect(document.at_css('#demo_requests_per_page')).to be_nil
    end

    it 'opens details outside the list frame and uses unique help identifiers' do
      demo_request
      get admin_demo_requests_path, params: { search: demo_request.name, sort: 'name' }

      document = Nokogiri::HTML(response.body)
      links = document.css("a[href^='#{admin_demo_request_path(demo_request)}']")
      expect(links).not_to be_empty
      expect(links.pluck('data-turbo-frame').uniq).to eq(['_top'])
      ids = document.css('#demo_requests_list [id]').pluck('id')
      expect(ids).to eq(ids.uniq)
    end

    it 'filters by status' do
      demo_request.update!(
        status: :contacted,
        contact_channel: 'whatsapp',
        contact_outcome: 'interested',
        contacted_at: Time.current
      )
      create(:demo_request, name: 'Pending Request', status: :pending)

      get admin_demo_requests_path, params: { status: 'contacted' }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(demo_request.name)
      expect(response.body).not_to include('Pending Request')
    end
  end

  describe 'GET /admin/demo_requests/:id' do
    it 'shows the request and activity history' do
      demo_request.activities.create!(action: 'created', details: 'Request created')

      get admin_demo_request_path(demo_request)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(demo_request.name, 'Request created')
    end
  end

  describe 'PATCH /admin/demo_requests/:id' do
    it 'updates status and records the change' do
      patch admin_demo_request_path(demo_request), params: {
        demo_request: { status: 'scheduled', scheduled_at: 2.hours.from_now }
      }

      expect(response).to redirect_to(admin_demo_request_path(demo_request))
      expect(demo_request.reload.status).to eq('scheduled')
      expect(demo_request.activities.where(action: 'status_changed')).to exist
      expect(demo_request.activities.where(action: 'communication_pending')).to exist
    end

    it 'adds an internal note' do
      patch admin_demo_request_path(demo_request), params: {
        demo_request: { note: 'Call the prospect tomorrow morning.' }
      }

      expect(response).to redirect_to(admin_demo_request_path(demo_request))
      expect(demo_request.reload.activities.where(action: 'note_added',
                                                  details: 'Call the prospect tomorrow morning.', user: admin)).to exist
    end

    it 'records a contact and follow-up' do
      follow_up_at = 2.days.from_now.change(sec: 0)

      patch admin_demo_request_path(demo_request), params: {
        demo_request: {
          contacted_at: Time.current,
          contact_channel: 'whatsapp',
          contact_outcome: 'interested',
          next_follow_up_at: follow_up_at,
          next_action: 'Enviar cotización'
        }
      }

      expect(response).to redirect_to(admin_demo_request_path(demo_request))
      demo_request.reload
      expect(demo_request.contact_channel).to eq('whatsapp')
      expect(demo_request.contact_outcome).to eq('interested')
      expect(demo_request.activities.where(action: 'contact_registered')).to exist
      expect(demo_request.activities.where(action: 'follow_up_scheduled')).to exist
    end

    it 'records the demo outcome' do
      patch admin_demo_request_path(demo_request), params: {
        demo_request: { demo_outcome: 'very_interested' }
      }

      expect(response).to redirect_to(admin_demo_request_path(demo_request))
      expect(demo_request.reload.activities.where(action: 'demo_outcome_recorded')).to exist
    end

    it 'records conversion activity' do
      patch admin_demo_request_path(demo_request), params: {
        demo_request: { status: 'converted' }
      }

      expect(response).to redirect_to(admin_demo_request_path(demo_request))
      expect(demo_request.reload.converted_at).to be_present
      expect(demo_request.activities.where(action: 'converted')).to exist
    end

    it 'rejects scheduling without a date' do
      patch admin_demo_request_path(demo_request), params: {
        demo_request: { status: 'scheduled' }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(demo_request.reload.status).to eq('pending')
      expect(Nokogiri::HTML(response.body).at_css('#demo_request_scheduled_at_error')).to be_present
    end

    it 'rejects an employee from another organization' do
      outsider = create(:user)
      create(:organization_membership, user: outsider, account_status: :active)

      patch admin_demo_request_path(demo_request), params: { demo_request: { assigned_to_id: outsider.id } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(demo_request.reload.assigned_to_id).to be_nil
      expect(Nokogiri::HTML(response.body).at_css('#demo_request_assigned_to_id_error')).to be_present
    end

    it 'records both changes when assigning and scheduling together' do
      assignee = create(:user)
      create(:organization_membership, user: assignee, organization: platform, account_status: :active)
      patch admin_demo_request_path(demo_request), params: {
        demo_request: { assigned_to_id: assignee.id, status: 'scheduled', scheduled_at: 3.days.from_now }
      }

      expect(response).to redirect_to(admin_demo_request_path(demo_request))
      expect(demo_request.activities.pluck(:action)).to include('assigned', 'status_changed')
    end

    it 'reschedules a previously scheduled lead and clears reminder timestamps' do
      demo_request.update!(status: :scheduled, scheduled_at: 2.days.from_now, reminder_24h_sent_at: Time.current)
      new_date = 4.days.from_now.change(usec: 0)
      expect do
        patch admin_demo_request_path(demo_request), params: { demo_request: { scheduled_at: new_date } }
      end.to have_enqueued_job(DemoRequestCommunicationJob)
      intents = demo_request.activities.where(action: 'communication_pending').map { |entry| JSON.parse(entry.details) }
      expect(intents).to include(a_hash_including('kind' => 'twenty_four_hours', 'scheduled_at' => new_date.to_i))
      expect(demo_request.reload.reminder_24h_sent_at).to be_nil
      expect(response).to redirect_to(admin_demo_request_path(demo_request))
    end

    it 'assigns a responsible user and records the change' do
      assignee = create(:user)
      create(:organization_membership, user: assignee, organization: platform, account_status: :active)

      patch admin_demo_request_path(demo_request), params: {
        demo_request: { assigned_to_id: assignee.id }
      }

      expect(response).to redirect_to(admin_demo_request_path(demo_request))
      expect(demo_request.reload.assigned_to).to eq(assignee)
      expect(demo_request.activities.where(action: 'assigned')).to exist
    end
  end
end
