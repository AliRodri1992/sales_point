# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin archived user restoration', type: :request do
  let(:organization) { create(:organization) }
  let(:role) { create(:system_role, :system, code: 'super_admin') }
  let(:administrator) { create(:user, system_roles: [role]) }
  let(:user) { create(:user, status: :deleted, user_type: :customer, deleted_at: Time.current) }

  before do
    permission = Permission.find_or_create_by!(code: 'users.restore') do |record|
      record.name = 'Restore users'
      record.module_name = 'Usuarios'
      record.status = :active
    end
    SystemRolePermission.find_or_create_by!(system_role: role, permission:)
    create(:organization_membership, user: administrator, organization:)
    create(:organization_membership, user:, organization:, account_status: :deleted)
    sign_in administrator
  end

  it 'shows the same Deltin help panels as the users directory' do
    get admin_user_restorations_path

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.css('.users-section-help [data-section-help-trigger]').pluck('aria-controls'))
      .to eq(%w[users-help-restorations users-help-restoration_search])
    expect(document.css('.users-section-help .promotion-help-panel img').size).to eq(2)
  end

  it 'exposes the reason as required without repeating its accessible name' do
    get admin_user_restorations_path
    doc = Nokogiri::HTML(response.body)
    label = doc.at_css("label[for='restore_reason_#{user.id}']")
    required_label = I18n.t('admin.users.ui.required_field')
    expect(label.text.scan(required_label).size).to eq(1)
    expect(doc.at_css("input#restore_reason_#{user.id}")['aria-required']).to eq('true')
  end

  it 'lists only archived accounts belonging to the current organization' do
    foreign = create(:user, status: :deleted, deleted_at: Time.current)
    create(:organization_membership, user: foreign, account_status: :deleted)
    get admin_user_restorations_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(user.email)
    expect(response.body).not_to include(foreign.email)
  end

  it 'restores the account to pending and records the reason' do
    post admin_user_restoration_path(user), params: { reason: 'Authorized review' }
    expect(response).to redirect_to(admin_user_path(user))
    expect(user.reload).to be_pending
    expect(UserStatusEvent.find_by!(user:, organization:).reason).to eq('Authorized review')
  end

  it 'creates a fresh invitation when restoring a pending account' do
    expect do
      post admin_user_restoration_path(user), params: { reason: 'Reactivación autorizada' }
    end.to change(UserInvitation, :count).by(1)

    expect(response).to redirect_to(admin_user_path(user))
    expect(user.reload).to be_pending
    expect(user.user_invitations.last).to be_usable
  end

  it 'does not invite a restored employee until new roles have been assigned' do
    user.update!(user_type: :employee)

    expect do
      post admin_user_restoration_path(user), params: { reason: 'Authorized review' }
    end.not_to change(UserInvitation, :count)
    expect(response).to redirect_to(admin_user_path(user))
    expect(user.reload).to be_pending
    expect(flash[:notice]).to eq(I18n.t('admin.users.ui.restored_needs_roles'))
  end

  it 'allows a restored employee to receive an invitation after an administrator assigns a role' do
    user.update!(user_type: :employee)
    post admin_user_restoration_path(user), params: { reason: 'Authorized review' }
    expect(user.reload).to be_pending
    expect(user.user_invitations).to be_empty

    invitation_permission = Permission.find_or_create_by!(code: 'users.resend_invitation') do |item|
      item.name = 'Resend user invitations'
      item.module_name = 'Usuarios'
      item.status = :active
    end
    SystemRolePermission.find_or_create_by!(system_role: role, permission: invitation_permission)

    role_for_employee = create(:system_role, :system, code: 'restored_employee_role')
    patch admin_user_path(user), params: { user: { system_role_ids: ['', role_for_employee.id.to_s] } }
    expect(response).to redirect_to(admin_user_path(user))

    expect do
      post admin_user_invitation_path(user)
    end.to change(UserInvitation, :count).by(1)
    expect(response).to redirect_to(admin_user_path(user))
    expect(user.user_invitations.last).to be_usable
  end

  it 'reports a missing reason without restoring the account' do
    post admin_user_restoration_path(user), params: { reason: '' }
    expect(response).to have_http_status(:unprocessable_content)
    expect(Nokogiri::HTML(response.body).at_css('#users_account_restoration_reason_error')).to be_present
    expect(Nokogiri::HTML(response.body).css('input[id^="restore_reason_"][required]')).to be_empty
    expect(user.reload).to be_deleted
  end

  it 'filters archived accounts without exposing other organizations' do
    found = create(:user, status: :deleted, deleted_at: Time.current, email: 'archived-find@example.com')
    create(:organization_membership, user: found, organization:, account_status: :deleted)

    get admin_user_restorations_path, params: { q: 'archived-find' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(found.email)
    expect(response.body).not_to include(user.email)
  end

  it 'paginates more than twenty archived user memberships' do
    20.times do |index|
      email = "archive-page-#{index}@example.com"
      archived = create(:user, status: :deleted, deleted_at: Time.current, email:)
      create(:organization_membership, user: archived, organization:, account_status: :deleted)
    end

    get admin_user_restorations_path, params: { page: 2 }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(user.email)
    expect(Nokogiri::HTML(response.body).at_css('nav[aria-label]')).to be_present
  end

  it 'reports when restoring a shared global deletion would revive access elsewhere' do
    other = create(:organization)
    create(:organization_membership, user:, organization: other, account_status: :active)

    post admin_user_restoration_path(user), params: { reason: 'Authorized review' }

    expect(response).to redirect_to(admin_user_restorations_path)
    expect(user.reload).to be_deleted
    expect(user.organization_memberships.find_by!(organization:)).to be_account_deleted
  end

  it 'rejects an archived account from another organization' do
    user.organization_memberships.find_by!(organization:).update!(organization: create(:organization))
    post admin_user_restoration_path(user), params: { reason: 'Review' }
    expect(response).to have_http_status(:not_found)
  end

  it 'requires explicit restoration permission' do
    role.system_role_permissions.destroy_all
    get admin_user_restorations_path
    expect(response).to have_http_status(:forbidden)
  end

  it 'rejects an ordinary administrator even with restoration permission' do
    role.update!(code: 'administrator')
    get admin_user_restorations_path
    expect(response).to have_http_status(:forbidden)
  end

  it 'reports a failed invitation after the account restoration has been committed' do
    allow(Users::InvitationDeliveryJob).to receive(:perform_later).and_raise(IOError, 'Queue unavailable')
    post admin_user_restoration_path(user), params: { reason: 'Authorized review' }
    expect(response).to redirect_to(admin_user_path(user))
    expect(flash[:alert]).to eq(I18n.t('admin.users.status_management.invitation_delivery_failed'))
    expect(user.reload).to be_pending
    expect(user.user_invitations.sole.delivery_status).to eq('failed')
  end
  it 'treats percent, underscore and backslash literally in archived accounts' do
    archived = {
      '%' => create(:user, username: 'shelf%match', status: :deleted, deleted_at: Time.current),
      '_' => create(:user, username: 'shelf_match', status: :deleted, deleted_at: Time.current),
      '\\' => create(:user, username: 'shelf\\match', status: :deleted, deleted_at: Time.current)
    }
    archived.each_value do |record|
      create(:organization_membership, user: record, organization:, account_status: :deleted)
    end
    foreign = create(:user, username: 'shelf%foreign', status: :deleted, deleted_at: Time.current)
    create(:organization_membership, user: foreign, account_status: :deleted)

    returned_ids = lambda do
      Nokogiri::HTML(response.body).css('form[action*="/restoration"]').filter_map do |form|
        form['action'][%r{/users/([0-9]+)/restoration}, 1]&.to_i
      end
    end
    archived.each do |character, expected_record|
      get admin_user_restorations_path, params: { q: character }
      expect(response).to have_http_status(:ok)
      expect(returned_ids.call).to eq([expected_record.id])
    end
    get admin_user_restorations_path, params: { q: 'SHELF' }
    expect(returned_ids.call).to match_array(archived.values.map(&:id))
    get admin_user_restorations_path, params: { q: '   ' }
    expect(returned_ids.call).to match_array([user.id, *archived.values.map(&:id)])
  end
end
