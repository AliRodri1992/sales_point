# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Branch-scoped user administration', type: :request do
  let(:organization) { create(:organization) }
  let(:first_branch) { create(:branch, organization:, operational_state: 'active', name: 'Branch One') }
  let(:second_branch) { create(:branch, organization:, operational_state: 'active', name: 'Branch Two') }
  let(:manager) { create(:user, :english) }
  let(:manager_role) { create(:system_role, :branch, code: 'local_user_manager') }
  let(:staff_role) { create(:system_role, :branch, code: 'local_user_staff') }
  let(:other_role) { create(:system_role, :branch, code: 'local_user_other') }
  let(:mine) { create(:user, email: 'staff-first@example.com') }
  let(:foreign) { create(:user, email: 'staff-second@example.com') }

  before do
    create(:organization_membership, user: manager, organization:)
    create(:organization_membership, user: mine, organization:)
    create(:organization_membership, user: foreign, organization:)
    create(:user_role, user: manager, system_role: manager_role, branch: first_branch)
    create(:user_role, user: mine, system_role: staff_role, branch: first_branch)
    create(:user_role, user: foreign, system_role: staff_role, branch: second_branch)

    %w[users.access users.index users.show users.create users.invite users.update].each do |code|
      permission = Permission.find_or_create_by!(code:) do |record|
        record.name = code
        record.module_name = 'Usuarios'
        record.status = :active
      end
      SystemRolePermission.find_or_create_by!(system_role: manager_role, permission:)
    end
    sign_in manager
  end

  it 'lists and opens only accounts assigned to the managed branch' do
    get admin_users_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(mine.email)
    expect(response.body).not_to include(foreign.email)

    get admin_user_path(mine)
    expect(response).to have_http_status(:ok)
    get admin_user_path(foreign)
    expect(response).to have_http_status(:not_found)
    get edit_admin_user_path(foreign)
    expect(response).to have_http_status(:not_found)
  end

  it 'does not leak users through forged role or branch filters' do
    get admin_users_path, params: { branch: second_branch.id, role: staff_role.id }
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(foreign.email)
    expect(response.body).not_to include(mine.email)
  end

  it 'shows the local role editor without editable identity or global roles' do
    get edit_admin_user_path(mine)
    expect(response).to have_http_status(:ok)
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("#user_branch_role_#{first_branch.id}_#{staff_role.id}")).to be_present
    expect(doc.css("input[name='user[email]']")).to be_empty
    expect(doc.css("input[name='user[system_role_ids][]']")).to be_empty
    expect(doc.css("input[name='user[branch_role_assignments][]']")).to be_present
    expect(response.body).not_to include('Branch Two')
  end

  it 'allows replacement of a local branch assignment and preserves other branches' do
    create(:user_role, user: mine, system_role: staff_role, branch: second_branch)
    patch admin_user_path(mine), params: {
      user: { branch_role_assignments: ['', "#{first_branch.id}:#{other_role.id}"] }
    }

    expect(response).to redirect_to(admin_user_path(mine))
    expect(mine.user_roles.active.exists?(branch: first_branch, system_role: other_role)).to be(true)
    expect(mine.user_roles.active.exists?(branch: first_branch, system_role: staff_role)).to be(false)
    expect(mine.user_roles.active.exists?(branch: second_branch, system_role: staff_role)).to be(true)
  end

  it 'rejects forged shared identity and global role changes' do
    global_role = create(:system_role, :system, code: 'forged_company_role')
    [
      { username: 'Forged new name', branch_role_assignments: ['', "#{first_branch.id}:#{staff_role.id}"] },
      { system_role_ids: ['', global_role.id.to_s] },
      { theme: 'theme-material-red' }
    ].each do |attributes|
      patch admin_user_path(mine), params: { user: attributes }
      expect(response).to have_http_status(:forbidden)
      expect(mine.reload.username).not_to eq('Forged new name')
      expect(mine.user_roles.active.where(branch_id: nil)).to be_empty
    end
  end

  it 'rejects forged role changes in another branch and privilege escalation' do
    elevated_role = create(:system_role, :branch, code: 'branch_user_destroy')
    permission = Permission.find_or_create_by!(code: 'users.destroy') do |record|
      record.name = 'Destroy users'
      record.module_name = 'Usuarios'
      record.status = :active
    end
    create(:system_role_permission, system_role: elevated_role, permission:)

    ["#{second_branch.id}:#{other_role.id}", "#{first_branch.id}:#{elevated_role.id}"].each do |token|
      patch admin_user_path(mine), params: { user: { branch_role_assignments: ['', token] } }
      expect(response).to have_http_status(:unprocessable_content)
    end

    expect(mine.user_roles.active.where(system_role: elevated_role)).to be_empty
    expect(mine.user_roles.active.exists?(branch: second_branch)).to be(false)
  end

  it 'can invite an employee only into an authorized branch without global roles' do
    get new_admin_user_path
    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css("#user_branch_role_#{first_branch.id}_#{staff_role.id}"))
      .to be_present

    post admin_users_path, params: {
      user: { email: 'new-local-employee@example.com', user_type: 'employee',
              theme: Theme::DEFAULT, branch_role_assignments: ['', "#{first_branch.id}:#{staff_role.id}"] }
    }

    created = User.find_by!(email: 'new-local-employee@example.com')
    expect(response).to have_http_status(:redirect)
    expect(created.user_roles.active.exists?(branch: first_branch, system_role: staff_role)).to be(true)
    expect(created.user_roles.active.where(branch_id: nil)).to be_empty
  end

  it 'requires a local assignment even for customers created by a branch manager' do
    post admin_users_path, params: {
      user: { email: 'unscoped-local-customer@example.com', user_type: 'customer', theme: Theme::DEFAULT,
              branch_role_assignments: [''] }
    }

    expect(response).to have_http_status(:unprocessable_content)
    expect(User.exists?(email: 'unscoped-local-customer@example.com')).to be(false)
    expect(Nokogiri::HTML(response.body).at_css('#user_branch_role_assignments_error')).to be_present
  end

  it 'does not promote a branch-only destroy grant through a different company status grant' do
    company_role = create(:system_role, :system, code: 'company_status_only')
    create(:user_role, user: manager, system_role: company_role, organization:)
    { manager_role => ['users.destroy'],
      company_role => %w[users.access users.suspend] }.each do |role, codes|
      codes.each do |code|
        permission = Permission.find_or_create_by!(code:) do |record|
          record.name = code
          record.module_name = 'Usuarios'
          record.status = :active
        end
        SystemRolePermission.find_or_create_by!(system_role: role, permission:)
      end
    end

    patch admin_user_status_path(mine), params: { transition: 'deleted', reason: 'Out of scope' }
    expect(response).to have_http_status(:unprocessable_content)
    expect(mine.reload).to be_active
    expect(UserStatusEvent.where(user: mine, to_status: 'deleted')).to be_empty
  end

  it 'denies company-wide suspension, deactivation and invitation resend' do
    patch admin_user_status_path(mine), params: { transition: 'deleted', reason: 'Not authorized' }
    expect(response).to have_http_status(:forbidden)
    post admin_user_invitation_path(mine)
    expect(response).to have_http_status(:forbidden)
    expect(mine.reload.deleted_at).to be_nil
  end
end
