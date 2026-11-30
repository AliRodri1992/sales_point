# frozen_string_literal: true

FactoryBot.define do
  factory :sat_tax do
    sequence(:code) { |n| format('%03d', n % 999) }
    description { 'Impuesto de prueba' }
    allows_withholding { true }
    allows_transfer { true }
    status { true }

    trait :active do
      status { true }
    end

    trait :deleted do
      deleted_at { Time.current }
    end
  end
end
