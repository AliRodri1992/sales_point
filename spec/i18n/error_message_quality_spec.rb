# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Actionable error messages' do
  let(:locales) { %i[es en ko] }

  it 'keeps invalid credentials and missing accounts indistinguishable' do
    locales.each do |locale|
      expect(I18n.t('devise.failure.invalid', locale: locale))
        .to eq(I18n.t('devise.failure.not_found_in_database', locale: locale))
      expect(I18n.t('devise.failure.user.invalid', locale: locale))
        .to eq(I18n.t('devise.failure.user.not_found_in_database', locale: locale))
    end
  end

  it 'explains account recovery without exposing internal implementation details' do
    keys = %w[
      devise.failure.inactive
      devise.failure.locked
      devise.failure.unconfirmed
      devise.passwords.no_token
      devise.omniauth_callbacks.failure
    ]
    locales.each do |locale|
      texts = keys.map { |key| I18n.t(key, locale: locale, kind: 'test') }

      texts.each do |message|
        expect(message).not_to match(/\b(?:backend|server|database|endpoint|api|mapbox|uppy)\b/i)
        expect(message).not_to match(/\b(?:oops|sorry)\b/i)
        expect(message.length).to be > 30
      end
    end
  end

  it 'provides the action needed after a failed role save' do
    locales.each do |locale|
      message = I18n.t('admin.system_roles.new.error_title', locale: locale)
      expect(message).to be_a(String)
      expect(message).not_to be_empty
      expect(message).to include('.').or include('。')
    end
  end
end
