FactoryBot.define do
  factory :branch do
    association :organization
    name { 'Sucursal Centro' }
    status { true }
    deleted_at { nil }

    transient do
      without_address { false }
      operational_state { nil }
    end

    trait :without_address do
      sequence(:code) { |n| "BR-LEGACY-#{n}" }
      transient do
        without_address { true }
      end

      # Legacy fixtures create the owner before its polymorphic address.
      # Production Branch validations still require an address on creation.
      to_create { |record| record.save!(validate: false) }
    end

    trait :registration_placeholder do
      transient do
        without_address { true }
        operational_state { 'preparing' }
      end

      registration_bootstrap { true }
    end

    after(:build) do |branch, evaluator|
      branch.operational_status = evaluator.operational_state || (branch.status ? 'active' : 'suspended')
      unless evaluator.without_address || branch.address
        branch.build_address(
          street: 'Av. Reforma',
          exterior_number: '100',
          neighborhood: 'Centro',
          city: 'Cuautitlán',
          state: 'Estado de México',
          country: Country.find_by(iso_alpha2: 'MX') || build(
            :country, name: 'México', iso_alpha2: 'MX', iso_alpha3: 'MEX', iso_numeric: '484'
          ),
          postal_code: '54800'
        )
      end
    end
  end
end
