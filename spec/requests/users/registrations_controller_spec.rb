# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Users::RegistrationsController, type: :request do
  let!(:administrator) { create(:system_role, :system, code: 'administrator') }
  let!(:permission) { create(:permission, status: :active) }
  let!(:base_currency) { create(:currency, code: 'MXN') }

  # Administrative permissions are provisioned automatically when created.

  let(:registration_params) do
    {
      user: {
        email: 'owner@example.com',
        password: 'password123',
        password_confirmation: 'password123'
      },
      setup_type: 'new',
      first_name: 'Ivan',
      last_name: 'Rodriguez',
      company_name: 'Delta Retail',
      tax_id: 'ABC123456789',
      business_sector: 'grocery',
      currency: 'MXN',
      terminals: '1',
      payment_integration: 'cash',
      terms: '1'
    }
  end

  it 'renders registration wizard icons using native Delta SVGs' do
    get new_user_registration_path

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.css('[data-registration-wizard-target="setupCard"] svg').size).to eq(4)
    expect(document.css('[data-registration-wizard-target="dropdown"] svg')).not_to be_empty
  end

  it 'creates the initial organization and signs the user in' do
    post user_registration_path, params: registration_params

    expect(response).to redirect_to(admin_dashboard_path)
    expect(User.find_by(email: 'owner@example.com').employee.organization).to be_present
    expect(Organization.count).to eq(1)
    expect(User.find_by!(email: 'owner@example.com').theme).to eq(Theme::DEFAULT)
    expect(administrator.permissions).to include(permission)
    expect(OrganizationMembership.count).to eq(1)
    expect(Branch.count).to eq(1)
    expect(Branch.first.address).to be_nil
    expect(Terminal.count).to eq(1)
    expect(User.find_by(email: 'owner@example.com').employee.organization.onboarding_status).to eq('pending')
  end

  it 'rolls back when terms are not accepted' do
    post user_registration_path, params: registration_params.merge(terms: '0')

    expect(response).to have_http_status(:unprocessable_content)
    expect(User.find_by(email: 'owner@example.com')).to be_nil
    expect(Organization.count).to eq(0)
  end

  it 'persists the time zone selected in the registration environment' do
    post user_registration_path, params: registration_params.merge(timezone: 'America/Tijuana')

    expect(response).to redirect_to(admin_dashboard_path)
    expect(OrganizationSetting.last.timezone).to eq('America/Tijuana')
  end
  it 'keeps entered business information and returns to the administrator step when a user is invalid' do
    post user_registration_path, params: registration_params.merge(
      user: registration_params[:user].merge(email: 'invalid-address'),
      company_name: 'My Shop'
    )

    expect(response).to have_http_status(:unprocessable_content)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('[data-registration-wizard-target="wrapper"]')['data-initial-step']).to eq('2')
    expect(document.at_css('input[name="company_name"]')['value']).to eq('My Shop')
    expect(Organization.count).to eq(0)
  end

  it 'rejects an unavailable currency without a server error' do
    post user_registration_path, params: registration_params.merge(currency: 'ZZZ')

    expect(response).to have_http_status(:unprocessable_content)
    expect(Organization.count).to eq(0)
    expect(response.body).to include(I18n.t('registration.validation.currency'))
  end

  it 'rejects incomplete migration setup before provisioning' do
    post user_registration_path, params: registration_params.merge(setup_type: 'migration')

    expect(response).to have_http_status(:unprocessable_content)
    expect(Organization.count).to eq(0)
  end

  it 'renders five labeled steps and a mobile-accessible heading' do
    get new_user_registration_path

    document = Nokogiri::HTML(response.body)
    expect(document.at_css('main h1')).to be_present
    expect(document.css('[data-registration-wizard-target="node"]').size).to eq(5)
    expect(document.css('[data-step-label]').size).to eq(5)
  end
  it 'renders a localized model error with the field name and accessibility association' do
    post user_registration_path, params: registration_params.merge(
      user: registration_params[:user].merge(email: 'invalid-address')
    )

    document = Nokogiri::HTML(response.body)
    error = document.at_css('#registration-user-email-error')
    expect(error).to be_present
    expect(error.text).to include(User.human_attribute_name(:email))
    expect(document.at_css('#user_email')['aria-describedby']).to eq('registration-user-email-error')
    expect(document.at_css('#user_email')['aria-invalid']).to eq('true')
  end

  it 'renders server field errors directly below inputs without empty gutters' do
    post user_registration_path, params: registration_params.merge(
      user: registration_params[:user].merge(email: 'invalid-address')
    )

    expect(response).to have_http_status(:unprocessable_content)
    document = Nokogiri::HTML(response.body)
    field = document.at_css('input#user_email')
    wrapper = field.ancestors.find { |element| element['data-field'] }
    expect(wrapper['class']).not_to include('pb-')
    expect(wrapper.at_css('[data-registration-field-error]')['class']).to include('mt-1')
    expect(wrapper.at_css('[data-registration-field-error]')['class']).not_to include('overflow-hidden')
    expect(document.at_css('[data-registration-form-card]')).to be_present
    expect(document.at_css('[data-terminal-target="loginCard"]')).to be_nil
  end
end
