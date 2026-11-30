# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'User invitation activation', type: :request do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, status: :pending, user_type: :customer) }

  before { create(:organization_membership, user:, organization:, account_status: :pending) }

  it 'renders translated required-field information only in pending invitation forms' do
    invitation = UserInvitation.issue!(user:, organization:)
    get user_invitation_path(token: invitation.raw_token)
    document = Nokogiri::HTML(response.body)
    form = document.at_css('form[novalidate]')
    expect(form.at_css('[role="note"]').text).to include(I18n.t('admin.users.ui.required_field_note'))
    expect(form.css('input[aria-required="true"]').size).to eq(2)
    %i[es en ko].each do |locale|
      expect(I18n.t('admin.users.ui.required_field_note', locale:)).to be_present
    end

    user.update!(status: :active)
    get user_invitation_path(token: invitation.raw_token)
    expect(Nokogiri::HTML(response.body).at_css('form[novalidate]')).to be_nil
  end

  it 'renders activation and accepts a valid one-time token' do
    invitation = UserInvitation.issue!(user:, organization:)
    get user_invitation_path(token: invitation.raw_token)
    expect(response).to have_http_status(:ok)
    patch accept_user_invitation_path(token: invitation.raw_token),
          params: { invitation: { password: 'newpassword123', password_confirmation: 'newpassword123' } }
    expect(response).to redirect_to(new_user_session_path)
    expect(user.reload).to be_active
  end

  it 'requires authenticated ownership before accepting an invitation to a second organization' do
    first_org = create(:organization)
    create(:organization_membership, user:, organization: first_org, account_status: :active)
    user.update!(status: :active)
    invitation = UserInvitation.issue!(user:, organization:)
    get user_invitation_path(token: invitation.raw_token)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('user_invitations.sign_in_first'))
    expect(response.body).to include(I18n.t('user_invitations.existing_description',
                                            organization: organization.name))
    expect(response.body).not_to include(I18n.t('user_invitations.description', organization: organization.name))

    patch accept_user_invitation_path(token: invitation.raw_token)
    expect(response).to have_http_status(:forbidden)

    sign_in user
    encrypted_password = user.reload.encrypted_password
    patch accept_user_invitation_path(token: invitation.raw_token)
    expect(response).to redirect_to(admin_dashboard_path)
    expect(user.reload.encrypted_password).to eq(encrypted_password)
    expect(user.organization_memberships.find_by!(organization:)).to be_account_active
    expect(invitation.reload.accepted_at).to be_present
  end

  it 'does not allow an expired invitation' do
    invitation = UserInvitation.issue!(user:, organization:)
    invitation.update!(expires_at: 1.minute.ago)
    get user_invitation_path(token: invitation.raw_token)
    expect(response).to have_http_status(:gone)
  end

  it 'rejects missing and unknown tokens on both activation endpoints' do
    [nil, 'unknown-token'].each do |token|
      get user_invitation_path(token:)
      expect(response).to have_http_status(:gone)
      patch accept_user_invitation_path(token:), params: { invitation: { password: 'password123' } }
      expect(response).to have_http_status(:gone)
    end
    expect(user.reload).to be_pending
  end

  it 'shows model validation below password fields without native required attributes' do
    invitation = UserInvitation.issue!(user:, organization:)
    get user_invitation_path(token: invitation.raw_token)
    document = Nokogiri::HTML(response.body)
    expect(document.css('form[novalidate]')).not_to be_empty
    expect(document.css('input[required], input[minlength]')).to be_empty

    patch accept_user_invitation_path(token: invitation.raw_token), params: {
      invitation: { password: 'short', password_confirmation: 'different' }
    }
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('#user_password_error')).to be_present
    expect(document.at_css('#invitation_password[aria-describedby="user_password_error"]')).to be_present
  end

  it 'keeps a usable invitation pending after password validation fails' do
    invitation = UserInvitation.issue!(user:, organization:)
    patch accept_user_invitation_path(token: invitation.raw_token), params: {
      invitation: { password: 'short', password_confirmation: 'different' }
    }
    expect(response).to have_http_status(:unprocessable_content)
    expect(user.reload).to be_pending
    expect(invitation.reload).to be_usable
  end

  %i[pending active].each do |status|
    it "returns gone if an invitation is revoked during acceptance for a #{status} account" do
      if status == :active
        user.update!(status:)
        create(:organization_membership, user:, account_status: :active)
        sign_in user
      end
      invitation = UserInvitation.issue!(user:, organization:)
      acceptance = status == :active ? :accept_existing! : :accept!
      allow_any_instance_of(UserInvitation).to receive(acceptance).and_wrap_original do |original, **args|
        invitation.update!(revoked_at: Time.current)
        original.call(**args)
      end

      patch accept_user_invitation_path(token: invitation.raw_token), params: {
        invitation: { password: 'newpassword123', password_confirmation: 'newpassword123' }
      }
      expect(response).to have_http_status(:gone)
      expect(invitation.reload.accepted_at).to be_nil
      expect(user.organization_memberships.find_by!(organization:)).to be_account_pending
    end
  end
end
