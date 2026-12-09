require 'rails_helper'

RSpec.describe Client, type: :model do
  subject(:client) { build(:client) }

  before { Client.unscoped.delete_all }

  describe 'validations' do
    it 'is valid with valid attributes' do
      expect(client).to be_valid
    end

    it 'requires code' do
      client.code = nil
      expect(client).not_to be_valid
    end

    it 'requires name' do
      client.name = nil
      expect(client).not_to be_valid
    end

    it 'rejects an invalid email' do
      client.email = 'invalid-email'
      expect(client).not_to be_valid
    end

    it 'rejects an invalid RFC' do
      client.rfc = 'INVALID'
      expect(client).not_to be_valid
    end

    it 'rejects an invalid postal code' do
      client.postal_code = '1234'
      expect(client).not_to be_valid
    end

    it 'rejects a negative credit limit' do
      client.credit_limit = -1
      expect(client).not_to be_valid
    end

    it 'accepts the maximum credit limit and rejects overflow and fractional cents' do
      client.credit_limit = '9999999999.99'
      expect(client).to be_valid

      %w[10000000000 1.001 invalid].each do |amount|
        client.credit_limit = amount
        expect(client).not_to be_valid
        expect(client.errors[:credit_limit]).to be_present
      end
    end

    it 'validates code uniqueness among non-deleted clients' do
      # Create an active client
      create(:client, organization: client.organization, code: 'CLI-TEST-001')

      # Any new client with same code (active or soft-deleted) should fail
      # because validation checks against active clients only
      expect(build(:client, organization: client.organization, code: 'CLI-TEST-001')).not_to be_valid
      deleted_duplicate = build(:client, organization: client.organization, code: 'CLI-TEST-001',
                                         deleted_at: Time.current)
      expect(deleted_duplicate).not_to be_valid
    end

    it 'allows reusing code after client is soft-deleted' do
      # Create and then soft-delete a client
      client = create(:client, code: 'CLI-TEST-002')
      client.update!(deleted_at: Time.current)

      # Now we can create a new client with same code
      new_client = build(:client, organization: client.organization, code: 'CLI-TEST-002')
      expect(new_client).to be_valid
    end

    it 'validates RFC uniqueness among non-deleted clients' do
      create(:client, organization: client.organization, rfc: 'XAXX010101001')

      duplicate = build(:client, organization: client.organization, rfc: 'XAXX010101001')
      expect(duplicate).not_to be_valid
    end
  end

  describe 'tenant ownership' do
    it 'requires an organization for new client records' do
      expect(build(:client, organization: nil)).not_to be_valid
    end

    it 'allows the same code and RFC across distinct organizations' do
      existing = create(:client, code: 'CLI-TENANT', rfc: 'XAXX010101995')
      other = build(:client, code: 'CLI-TENANT', rfc: 'XAXX010101995')
      expect(other.organization).not_to eq(existing.organization)
      expect(other).to be_valid
    end
  end

  describe 'normalization' do
    it 'normalizes fields before validation' do
      client.code = '  CLI-0001  '
      client.name = '  Cliente Demo  '
      client.email = '  CLIENTE@EXAMPLE.COM  '
      mobile = client.phones.build(number: ' 5555555555 ', kind: 'mobile', primary: true,
                                   organization: client.organization)
      client.rfc = ' xaxx010101001 '
      client.postal_code = ' 06000 '
      client.notes = '  Nota  '

      client.valid?

      expect(client.code).to eq('CLI-0001')
      expect(client.name).to eq('Cliente Demo')
      expect(client.email).to eq('cliente@example.com')
      expect(mobile.number).to eq('+525555555555')
      expect(client.rfc).to eq('XAXX010101001')
      expect(client.postal_code).to eq('06000')
      expect(client.notes).to eq('Nota')
    end

    it 'stores blank optional values as nil' do
      client.email = ' '
      client.rfc = ' '
      client.postal_code = ' '
      client.notes = ' '

      client.valid?

      expect(client.email).to be_nil
      expect(client.rfc).to be_nil
      expect(client.postal_code).to be_nil
      expect(client.notes).to be_nil
    end
  end

  describe 'scopes' do
    it '.not_deleted excludes soft-deleted clients' do
      active_client = create(:client)
      deleted_client = create(:client, :deleted)

      expect(Client.not_deleted).to include(active_client)
      expect(Client.not_deleted).not_to include(deleted_client)
    end

    it '.available returns active non-deleted clients' do
      active_client = create(:client, status: :active)
      inactive_client = create(:client, status: :inactive)
      deleted_client = create(:client, :deleted, status: :active)

      expect(Client.available).to include(active_client)
      expect(Client.available).not_to include(inactive_client)
      expect(Client.available).not_to include(deleted_client)
    end
  end

  describe 'SAT fiscal regime validity' do
    it 'rejects expired regimes on new customer records' do
      expired = create(:sat_fiscal_regime, valid_from: 2.years.ago, valid_to: 1.year.ago)
      expect(build(:client, sat_fiscal_regime: expired)).not_to be_valid
    end

    it 'retains a historical expired regime when other fields are edited' do
      regime = create(:sat_fiscal_regime, valid_from: 2.years.ago, valid_to: 1.year.from_now)
      saved = create(:client, sat_fiscal_regime: regime)
      regime.update!(valid_to: 1.day.ago)
      saved.name = 'Updated customer'
      expect(saved).to be_valid
    end
  end

  describe 'associations' do
    it 'allows the fiscal regime to be optional' do
      expect(client.sat_fiscal_regime).to be_nil
    end
  end

  it 'restricts organization lookups to their owner, including when the owner is absent' do
    organization = create(:organization)
    owned = create(:client, organization:)
    create(:client, organization: create(:organization))

    expect(described_class.for_organization(organization)).to contain_exactly(owned)
    expect(described_class.for_organization(nil)).to be_empty
  end
end
