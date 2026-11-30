# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Audited users listing', type: :request do
  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, system_roles: [create(:system_role, :system, code: 'administrator')]) }

  before do
    create(:organization_membership, user: administrator, organization:)
    sign_in administrator
  end

  it 'shows local membership status in desktop and mobile layouts' do
    target = create(:user, email: 'status-specific@example.com')
    create(:organization_membership, user: target, organization:, account_status: :suspended)

    get admin_users_path

    document = Nokogiri::HTML(response.body)
    card = document.css('article[data-skeleton-record]').find { |node| node.text.include?(target.email) }
    row = document.css('tr[data-skeleton-record]').find { |node| node.text.include?(target.email) }
    label = I18n.t('admin.users.statuses.suspended')
    expect(card.text).to include(label)
    expect(row.text).to include(label)
  end

  it 'distinguishes local active membership from globally inaccessible account status' do
    target = create(:user, email: 'globally-suspended@example.com', status: :suspended)
    create(:organization_membership, user: target, organization:, account_status: :active)

    get admin_users_path

    document = Nokogiri::HTML(response.body)
    row = document.css('tr[data-skeleton-record]').find { |node| node.text.include?(target.email) }
    card = document.css('article[data-skeleton-record]').find { |node| node.text.include?(target.email) }
    message = I18n.t('admin.users.ui.effective_access_unavailable')
    expect(row.text).to include(message)
    expect(card.text).to include(message)
  end

  it 'matches status metrics to non-deleted users in the directory' do
    hidden = create(:user, status: :deleted, deleted_at: Time.current)
    create(:organization_membership, user: hidden, organization:, account_status: :active)

    get admin_users_path

    expect(response).to have_http_status(:ok)
    doc = Nokogiri::HTML(response.body)
    metric_label = I18n.t('admin.users.ui.metrics.active')
    cards = doc.css('section[aria-label] > div')
    active_card = cards.find { |card| card.text.include?(metric_label) }
    expect(active_card).to be_present
    expect(active_card.css('p').last.text.strip).to eq('1')
    expect(response.body).not_to include(hidden.email)
  end

  it 'uses the effective direction consistently in rows, selector and accessible headings' do
    alpha = create(:user, username: 'AlphaSort', email: 'sort-direct-a@example.com')
    zulu = create(:user, username: 'ZuluSort', email: 'sort-direct-z@example.com')
    [alpha, zulu].each { |record| create(:organization_membership, user: record, organization:) }

    ascending = %w[AlphaSort ZuluSort]
    descending = %w[ZuluSort AlphaSort]
    { nil => ascending, 'unknown' => ascending,
      'asc' => ascending, 'desc' => descending }.each do |direction, names|
      get admin_users_path, params: { q: 'sort-direct-', sort: 'users.username', direction: }
      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.css('tr[data-skeleton-record] td:first-child p.font-semibold').map(&:text)).to eq(names)
      expected = direction == 'desc' ? 'descending' : 'ascending'
      expect(doc.css('th[aria-sort]').first['aria-sort']).to eq(expected)
      expect(doc.at_css('form.users-directory-sort input[name="direction"]')['value'])
        .to eq(direction == 'desc' ? 'desc' : 'asc')
    end
  end

  it 'pluralizes results counts correctly in es, en and ko' do
    counts = [0, 1, 2]
    { es: ['0 usuarios encontrados', '1 usuario encontrado', '2 usuarios encontrados'],
      en: ['0 users found', '1 user found', '2 users found'],
      ko: ['사용자 0명', '사용자 1명', '사용자 2명'] }.each do |locale, expected|
      expect(counts.map { |count| I18n.t('admin.users.ui.results_count', locale:, count:) })
        .to eq(expected)
    end
  end

  it 'exposes a single required annotation on the deactivation reason' do
    get admin_users_path
    doc = Nokogiri::HTML(response.body)
    label = doc.at_css('label[for="users-deactivation-reason"]')
    required_label = I18n.t('admin.users.ui.required_field')
    expect(label.text.scan(required_label).size).to eq(1)
    expect(doc.at_css('#users-deactivation-reason')['aria-required']).to eq('true')
  end

  it 'exposes the active sort direction to screen readers' do
    get admin_users_path, params: { sort: 'users.username', direction: 'asc' }

    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css('th[aria-sort="ascending"]')).to be_present
    expect(doc.css('th[aria-sort="none"]')).not_to be_empty
  end

  it 'excludes revoked assignments from the role filter' do
    target = create(:user, email: 'revoked-search@example.com')
    create(:organization_membership, user: target, organization:)
    role = create(:system_role, :system, code: 'revoked_search')
    create(:user_role, user: target, system_role: role, deleted_at: 2.days.ago)

    get admin_users_path, params: { role: role.id }

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(target.email)
  end

  it 'uses full navigation for filters, sorting and deletion' do
    target = create(:user, email: 'navigation-audit@example.com')
    create(:organization_membership, user: target, organization:)

    get admin_users_path

    document = Nokogiri::HTML(response.body)
    filters = document.at_css('form[action="/admin/users"]')
    expect(filters['data-turbo-frame']).to eq('_top')
    expect(filters['data-controller']).to include('users-filters')
    expect(filters['data-action']).to include('change->users-filters#filterChanged')
    sort = document.css('a').find { |link| link['href']&.include?('sort=users') }
    expect(sort['data-turbo-frame']).to eq('_top')
    deactivation = document.at_css('dialog[data-user-deactivation-target="dialog"]')
    expect(deactivation).to be_present
    expect(deactivation.at_css('input[name="transition"]')['value']).to eq('deleted')
    expect(document.at_css('textarea#users-deactivation-reason[required]')).to be_nil
  end

  it 'does not issue branch lookups per row when roles are displayed' do
    branch = create(:branch, organization:, operational_state: 'active')
    role = create(:system_role, :branch, code: 'bulk_list_branch_role')
    8.times do |index|
      target = create(:user, email: "bulk-role-#{index}@example.com")
      create(:organization_membership, organization:, user: target)
      create(:user_role, user: target, branch:, system_role: role)
    end

    count_branch_queries = lambda do |filters|
      queries = []
      subscriber = ActiveSupport::Notifications.subscribe('sql.active_record') do |_name, _start, _finish, _id, data|
        first_table = data[:sql].to_s.match(/\bFROM\s+"([^"]+)"/)&.captures&.first
        queries << data[:sql] if first_table == 'branches'
      end
      begin
        get admin_users_path, params: filters
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end
      expect(response).to have_http_status(:ok)
      queries.length
    end

    single = count_branch_queries.call(q: 'bulk-role-0@example.com')
    multiple = count_branch_queries.call({})
    expect(multiple - single).to be <= 2
  end

  it 'shows status history on an authorized user detail' do
    target = create(:user, email: 'history-visible@example.com')
    create(:organization_membership, user: target, organization:)
    UserStatusEvent.create!(
      user: target, actor: administrator, organization:, from_status: 'pending',
      to_status: 'active', reason: 'Membership history is visible'
    )

    get admin_user_path(target)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Membership history is visible')
  end

  it 'sorts by status in the current organization independently of global account status' do
    pending = create(:user, email: 'sort-local-pending@example.com')
    suspended = create(:user, email: 'sort-local-suspended@example.com')
    create(:organization_membership, user: pending, organization:, account_status: :pending)
    create(:organization_membership, user: suspended, organization:, account_status: :suspended)
    create(:organization_membership, user: pending, account_status: :active)

    get admin_users_path, params: { sort: 'users.status', direction: 'desc' }
    expect(response).to have_http_status(:ok)
    rows = Nokogiri::HTML(response.body).css('tr[data-skeleton-record]').map(&:text)
    expect(rows.first).to include(suspended.email)
    expect(rows.second).to include(pending.email)
    expect(rows.size).to eq(3)
  end
end
