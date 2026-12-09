# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Rack::Attack do
  let(:app) { ->(_env) { [200, { 'Content-Type' => 'text/plain' }, ['ok']] } }
  let(:client) { Rack::MockRequest.new(described_class.new(app)) }
  let(:ip) { '203.0.113.8' }

  around do |example|
    previous_store = described_class.cache.store
    previous_enabled = described_class.enabled
    described_class.cache.store = ActiveSupport::Cache::MemoryStore.new
    described_class.enabled = true
    example.run
  ensure
    described_class.cache.store = previous_store
    described_class.enabled = previous_enabled
  end

  def request(path, method: :get, user_id: nil, address: ip)
    warden = user_id && double('warden', user: Struct.new(:id).new(user_id))
    env = { 'REMOTE_ADDR' => address }
    env['warden'] = warden if warden
    client.request(method, path, env).status
  end

  it 'permits 120 admin requests per authenticated user without sharing a quota across coworkers' do
    120.times { expect(request('/admin/suppliers', user_id: 10)).to eq(200) }

    expect(request('/admin/suppliers', user_id: 10)).to eq(429)
    expect(request('/admin/suppliers', user_id: 20)).to eq(200)
  end

  it 'uses IP fallback for anonymous administrative requests' do
    120.times { expect(request('/admin/suppliers')).to eq(200) }

    expect(request('/admin/suppliers')).to eq(429)
    expect(request('/admin/suppliers', address: '203.0.113.9')).to eq(200)
  end

  it 'permits 20 geocoding requests per minute independently of normal admin activity' do
    path = '/admin/suppliers/1/address_location_suggestion'
    20.times { expect(request(path, method: :post, user_id: 10)).to eq(200) }

    expect(request(path, method: :post, user_id: 10)).to eq(429)
    expect(request('/admin/suppliers', user_id: 10)).to eq(200)
  end

  it 'permits 120 map requests per minute' do
    path = '/admin/suppliers/1/address_map'
    120.times { expect(request(path, user_id: 10)).to eq(200) }

    expect(request(path, user_id: 10)).to eq(429)
    expect(request('/admin/suppliers', user_id: 10)).to eq(200)
  end

  it 'limits public demo submissions separately from other requests' do
    5.times { expect(request('/demo_requests', method: :post)).to eq(200) }

    expect(request('/demo_requests', method: :post)).to eq(429)
    expect(request('/demo_requests/new')).to eq(200)
    expect(request('/demo_requests', method: :post, address: '203.0.113.9')).to eq(200)
  end

  it 'keeps login attempts limited to five per minute' do
    5.times { expect(request('/users/sign_in', method: :post)).to eq(200) }

    expect(request('/users/sign_in', method: :post)).to eq(429)
  end

  it 'throttles normalized email addresses across different IPs' do
    20.times do |index|
      response = client.request(:post, '/users/sign_in',
                                'REMOTE_ADDR' => "203.0.113.#{index + 20}",
                                params: { user: { email: '  TEST@EXAMPLE.COM ' } })
      expect(response.status).to eq(200)
    end

    response = client.request(:post, '/users/sign_in',
                              'REMOTE_ADDR' => '203.0.113.99',
                              params: { user: { email: 'test@example.com' } })
    expect(response.status).to eq(429)
  end

  it 'does not crash on malformed sign-in parameters' do
    response = client.request(:post, '/users/sign_in',
                              'REMOTE_ADDR' => ip,
                              params: { user: 'not-a-hash' })
    expect(response.status).to eq(200)
  end

  it 'localizes throttle feedback using the terminal language cookie' do
    6.times do
      response = client.request(:post, '/users/sign_in',
                                'REMOTE_ADDR' => ip,
                                'HTTP_COOKIE' => 'terminal_language=es')
      next unless response.status == 429

      expect(response.body).to include('Demasiados intentos')
      expect(response['Retry-After']).to eq('60')
    end
  end

  it 'retains a global rate limit of 1,200 requests per IP within five minutes' do
    1_200.times { expect(request('/up')).to eq(200) }

    expect(request('/up')).to eq(429)
    expect(request('/up', address: '203.0.113.9')).to eq(200)
  end

  it 'places Rack::Attack after Warden to enable user-scoped discrimination' do
    middlewares = Rails.application.middleware.map(&:klass)
    expect(middlewares.index(described_class)).to be > middlewares.index(Warden::Manager)
  end
end
