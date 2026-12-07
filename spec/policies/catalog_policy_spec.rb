# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CatalogPolicy do
  { LanguagePolicy => 'languages', ProductPolicy => 'products', ClientPolicy => 'customers',
    CategoryPolicy => 'categories' }.each do |policy_class, prefix|
    describe policy_class do
      let(:user) { build(:user) }
      let(:permissions) { [] }
      let(:policy) { policy_class.new(user, Object.new) }

      before do
        allow(user).to receive(:admin?).and_return(false)
        allow(user).to receive(:permission?) { |code| permissions.include?(code) }
      end

      CatalogPolicy::ACTIONS.each do |action|
        it "requires the specific #{action} permission rather than module access alone" do
          permissions << "#{prefix}.access"
          expect(policy.public_send("#{action}?")).to be(false)
        end

        it "permits #{action} independently of the other CRUD actions" do
          permissions.push("#{prefix}.access", "#{prefix}.#{action}", 'users.invite')
          expect(policy.public_send("#{action}?")).to be(true)
          (CatalogPolicy::ACTIONS - [action]).each do |other|
            expect(policy.public_send("#{other}?")).to be(false)
          end
        end

        it "blocks #{action} when the module is disabled" do
          permissions.push("#{prefix}.#{action}", 'users.invite')
          expect(policy.public_send("#{action}?")).to be(false)
        end
      end
    end
  end

  describe UserPolicy do
    let(:organization) { create(:organization) }
    let(:actor) { create(:user) }
    let(:role) { create(:system_role, :system, :active) }

    before do
      create(:organization_membership, organization:, user: actor)
      create(:user_role, organization:, user: actor, system_role: role)
    end

    def grant(*codes)
      codes.each do |code|
        permission = Permission.find_by(code:) || create(:permission, code:, status: :active)
        create(:system_role_permission, system_role: role, permission:)
      end
    end

    def allowed_actions
      CurrentOrganizationAccess.set(organization:, enforce_tenant: true) do
        policy = described_class.new(actor, User)
        CatalogPolicy::ACTIONS.select { |action| policy.public_send("#{action}?") }
      end
    end

    CatalogPolicy::ACTIONS.each do |action|
      it "requires the specific #{action} grant" do
        grant('users.access')
        expect(allowed_actions).to be_empty
      end

      it "permits only #{action} with the required global grants" do
        grant('users.access', "users.#{action}", 'users.invite')
        expect(allowed_actions).to eq([action])
      end

      it "denies #{action} without module access" do
        grant("users.#{action}", 'users.invite')
        expect(allowed_actions).to be_empty
      end
    end

    it 'does not permit creation without invitation permission' do
      grant('users.access', 'users.create')
      expect(allowed_actions).to be_empty
    end

    it 'does not inherit administrator status from a different selected organization' do
      other = create(:organization)
      create(:organization_membership, organization: other, user: actor)
      admin_role = create(:system_role, :system, code: 'administrator')
      create(:user_role, organization: other, user: actor, system_role: admin_role)

      CurrentOrganizationAccess.set(organization: other, enforce_tenant: true) do
        access = Users::AdministrationAccess.new(actor:, organization:)
        expect(access.company?(:index)).to be(false)
      end
    end

    it 'does not reuse global grants in another organization' do
      grant('users.access', 'users.index')
      CurrentOrganizationAccess.set(organization: create(:organization), enforce_tenant: true) do
        expect(described_class.new(actor, User).index?).to be(false)
      end
    end
  end

  { ClientPolicy => :client, UnitOfMeasurePolicy => :unit_of_measure }.each do |policy_class, factory|
    it "isolates #{factory} records and returns an empty scope without a selected organization" do
      organization = create(:organization)
      member = create(:user)
      create(:organization_membership, organization:, user: member)
      owned = create(factory, organization:)
      create(factory, organization: create(:organization))
      retired = create(factory, organization:)
      retired.update!(deleted_at: Time.current)
      policy_scope = policy_class::Scope.new(member, owned.class)

      CurrentOrganizationAccess.set(organization:) do
        expect(policy_scope.resolve).to contain_exactly(owned)
      end
      CurrentOrganizationAccess.set(organization: nil) do
        expect(policy_scope.resolve).to be_empty
      end
    end
  end
end
