# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'default theme' do
    it 'uses Delta Emerald for new accounts while retaining an explicitly selected legacy theme' do
      expect(described_class.new.theme).to eq(Theme::DEFAULT)
      expect(build(:user).theme).to eq('theme-delta-emerald')

      existing = create(:user, theme: 'theme-material-red')
      expect(existing.reload.theme).to eq('theme-material-red')
    end
  end

  describe 'user type validation' do
    it 'shows only the required error for an unselected user type' do
      user = build(:user)

      [nil, ''].each do |value|
        user.user_type = value

        expect(user).to be_invalid
        expect(user.errors.where(:user_type).map(&:type)).to eq([:blank])
      end
    end

    it 'still rejects a supplied user type that is not allowed' do
      user = build(:user, user_type: 'unsupported')

      expect(user).to be_invalid
      expect(user.errors.of_kind?(:user_type, :inclusion)).to be(true)
      expect(user.errors.of_kind?(:user_type, :blank)).to be(false)
      expect(user.errors[:user_type]).to eq([I18n.t('errors.messages.invalid')])
      expect(user.errors[:user_type]).not_to include(I18n.t('errors.messages.inclusion'))
    end
  end

  describe 'admin user creation validation' do
    it 'requires a global or branch role for an employee only in the admin creation context' do
      user = build(:user)
      user.admin_role_selection_required = true
      user.admin_selected_system_roles = []
      user.admin_selected_branch_roles = []

      expect(user).to be_invalid
      expect(user.errors.added?(:system_role_ids, :at_least_one)).to be(true)

      user.admin_selected_branch_roles = [[1, 2]]
      expect(user).to be_valid

      user.admin_selected_branch_roles = []
      user.user_type = 'customer'
      expect(user).to be_valid
    end

    it 'validates length limits and removes surrounding whitespace from account details' do
      user = build(:user, email: '  PERSON@Example.com  ', username: '  Operator  ')
      expect(user.email).to eq('person@example.com')
      expect(user.username).to eq('Operator')

      user.username = 'X' * 101
      expect(user).to be_invalid
      expect(user.errors.added?(:username, :too_long, count: 100)).to be(true)

      user.username = 'Operator'
      user.email = "#{'a' * 250}@example.com"
      expect(user).to be_invalid
      expect(user.errors.added?(:email, :too_long, count: 254)).to be(true)
    end

    it 'rejects unavailable selected languages while allowing no language' do
      language = Language.find_by(code: 'en') || create(:language, :english)
      language.update!(status: :inactive)
      user = build(:user, language:)
      expect(user).to be_invalid
      expect(user.errors.added?(:language_id, :unavailable)).to be(true)

      user.language = nil
      expect(user).to be_valid
    end
  end

  describe '#admin?' do
    it 'ignores revoked administrative assignments' do
      role = create(:system_role, :system, code: 'administrator')
      member = create(:user)
      assignment = create(:user_role, user: member, system_role: role)

      expect(member.admin?).to be(true)
      assignment.update!(deleted_at: Time.current)
      expect(member.reload.admin?).to be(false)
    end
  end

  describe '#admin?' do
    let(:user) { create(:user) }

    it 'recognizes administrator' do
      role = create(:system_role, :system, code: 'administrator')
      create(:user_role, user:, system_role: role)

      expect(user.admin?).to be(true)
    end

    it 'recognizes super admin' do
      role = create(:system_role, :system, code: 'super_admin')
      create(:user_role, user:, system_role: role)

      expect(user.admin?).to be(true)
    end

    it 'returns false without admin role' do
      expect(user.admin?).to be(false)
    end
  end

  describe '#role?' do
    let(:user) { create(:user) }
    let(:role) { create(:system_role, :branch, code: 'sales') }

    it 'recognizes a matching role' do
      branch = create(:branch)
      create(:organization_membership, user:, organization: branch.organization)
      create(:user_role, user:, system_role: role, branch:)

      expect(user.role?('sales')).to be(true)
    end

    it 'returns false without role' do
      expect(user.role?('sales')).to be(false)
    end

    it 'filters by branch' do
      branch = create(:branch)
      create(:organization_membership, user:, organization: branch.organization)
      create(:user_role, user:, system_role: role, branch:)

      expect(user.role?('sales', branch:)).to be(true)
      expect(user.role?('sales', branch: create(:branch))).to be(false)
    end
  end

  describe '#permission?' do
    let(:user) { create(:user) }
    let(:role) { create(:system_role, :system, code: 'administrator') }
    let(:permission) { create(:permission, code: 'categories.access') }

    before { create(:user_role, user:, system_role: role) }

    it 'recognizes active permission automatically assigned to administrators' do
      permission

      expect(user.permission?('categories.access')).to be(true)
      expect(role.permissions).to include(permission)
    end

    it 'returns false without permission' do
      expect(user.permission?('categories.access')).to be(false)
    end

    it 'rejects inactive permission even if the administrator was assigned previously' do
      permission.update!(status: :inactive)

      expect(user.permission?('categories.access')).to be(false)
    end
  end

  describe '#initials and #display_name' do
    it 'uses username' do
      user = build(:user, username: 'John Doe', email: 'john.doe@example.com')

      expect(user.initials).to eq('JD')
      expect(user.display_name).to eq('John Doe')
    end

    it 'falls back to email' do
      user = build(:user, username: nil, email: 'john.doe@example.com')

      expect(user.initials).to eq('JD')
      expect(user.display_name).to eq('JD')
    end

    it 'uses two characters for single-word usernames' do
      expect(build(:user, username: 'ivan').initials).to eq('IV')
    end

    it 'supports accented names without changing the displayed username' do
      user = build(:user, username: 'Álvaro Núñez')
      expect(user.initials).to eq('ÁN')
      expect(user.display_name).to eq('Álvaro Núñez')
    end

    it 'uses two characters for single-part email aliases' do
      expect(build(:user, username: nil, email: 'ivan@example.com').initials).to eq('IV')
    end

    it 'returns a safe placeholder when a draft user has no name or email' do
      user = build(:user, username: nil, email: nil)

      expect(user.initials).to eq('U')
      expect(user.display_name).to eq('U')
    end
  end

  describe '#display_role_name' do
    it 'returns nil without an active assigned role' do
      expect(create(:user).display_role_name).to be_nil
    end

    it 'returns the name of an active assigned role' do
      user = create(:user)
      role = create(:system_role, :system, name: 'Supervisor', code: 'supervisor')
      create(:user_role, user:, system_role: role)

      expect(user.display_role_name).to eq('Supervisor')
    end
  end

  describe 'email validation' do
    subject(:user) { build(:user) }

    it 'accepts valid email' do
      user.email = 'user@example.com'

      expect(user).to be_valid
    end

    it 'rejects invalid email' do
      user.email = 'invalid-email'

      expect(user).to be_invalid
      expect(user.errors[:email]).to be_present
    end
  end

  describe '.online_user_ids and #online?' do
    it 'converts ids to integers' do
      redis = instance_double(Redis)
      allow(User).to receive(:presence_redis).and_return(redis)
      allow(redis).to receive(:zremrangebyscore)
      allow(redis).to receive(:zrange).and_return(%w[1:tab-a 2:tab-b])

      expect(User.online_user_ids).to eq([1, 2])
    end

    it 'returns true online' do
      allow(User).to receive(:online_user_ids).and_return([7])

      expect(build(:user, id: 7).online?).to be(true)
    end

    it 'returns false offline' do
      allow(User).to receive(:online_user_ids).and_return([])

      expect(build(:user, id: 7).online?).to be(false)
    end
  end
end
