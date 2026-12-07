# frozen_string_literal: true

require 'rails_helper'
require 'fileutils'

RSpec.describe 'Admin users redesigned screens', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:organization) { create(:organization) }
  let(:admin) { create(:user, :english) }

  before do
    create(:organization_membership, organization:, user: admin)
    create(:user_role, user: admin, system_role: create(:system_role, :system, code: 'administrator'))
    create(:system_role, :system, code: 'user_directory_test_role')
    Warden.test_mode!
    login_as(admin, scope: :user)
  end

  after do
    page.driver.browser.manage.window.resize_to(1400, 900)
    Warden.test_reset!
  end

  scenario 'shows useful cards and accessible actions without horizontal overflow on mobile' do
    target = create(:user, username: 'Mobile Employee', email: 'mobile@example.com')
    create(:organization_membership, organization:, user: target)
    page.driver.browser.manage.window.resize_to(390, 844)

    visit admin_users_path

    expect(page).to have_css('#users-filter-search')
    expect(page).to have_css('#users-filters-title', text: 'Search filters', exact_text: true)
    expect(page).to have_css('summary.delta-advanced-filter-trigger .products-filters__advanced-symbol svg')
    expect(page).to have_css('section[aria-labelledby="users-results-title"]')
    expect(page).to have_css('article[data-skeleton-record]', minimum: 1)
    expect(page).to have_css('a[aria-label="View"]', minimum: 1)
    expect(page).to have_no_css('input[type="radio"]', visible: :all)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth + 2')).to be(true)
  end

  scenario 'checks directory, creation, editing and details at three viewport sizes with screenshots' do
    target = create(:user, username: 'Visual QA Employee', email: 'visual-qa@example.com')
    create(:organization_membership, organization:, user: target)
    screens = {
      'directory' => admin_users_path,
      'create' => new_admin_user_path,
      'edit' => edit_admin_user_path(target),
      'detail' => admin_user_path(target)
    }
    screenshot_dir = Rails.root.join('tmp/users-visual-qa')
    FileUtils.mkdir_p(screenshot_dir)

    { 'desktop' => 1440, 'tablet' => 768, 'mobile' => 390 }.each do |size, width|
      page.driver.browser.manage.window.resize_to(width, 900)

      screens.each do |screen, path|
        visit path
        expect(page).to have_current_path(path)
        # Intentional screenshot collection for visual QA artifacts in Users CI.
        # rubocop:disable-next Lint/Debugger
        page.save_screenshot(screenshot_dir.join("#{size}-#{screen}.png").to_s)
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth + 2')).to be(true)

        next unless size == 'desktop' && screen == 'edit'

        top_offset = page.evaluate_script(<<~JS)
          Math.abs(
            document.querySelector('section[aria-labelledby="users-identity-title"]').getBoundingClientRect().top -
            document.querySelector('form[data-controller="user-access"] > aside > div').getBoundingClientRect().top
          )
        JS
        expect(top_offset).to be <= 4
      end
    end
  end

  scenario 'removes a filter chip without losing other active filters on mobile' do
    page.driver.browser.manage.window.resize_to(390, 844)
    visit admin_users_path(q: 'example', status: 'active')

    expect(page).to have_css('#users-active-filters a[data-user-filter]', count: 2)
    find('#users-active-filters a[data-user-filter="status"]').click

    expect(page).to have_current_path(admin_users_path(q: 'example'))
    expect(page).to have_css('#users-active-filters a[data-user-filter="q"]')
    expect(page).to have_no_css('#users-active-filters a[data-user-filter="status"]')
    expect(page).to have_field('q', with: 'example')
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth + 2')).to be(true)
  end

  scenario 'places the review near submit and shows Deltín without horizontal overflow' do
    page.driver.browser.manage.window.resize_to(390, 844)
    visit new_admin_user_path

    expect(page).to have_css('#users-create-deltin img[alt="Deltín, the Delta POS mascot"]')
    expect(page).to have_css('#users-review-title', text: 'Before saving')
    expect(page).to have_no_css('.users-create-workspace aside')
    order = page.evaluate_script(<<~JS)
      ['users-create-deltin', 'users-identity-title', 'users-preferences-title', 'users-review-title']
        .map((id) => document.getElementById(id)?.getBoundingClientRect().top)
    JS
    expect(order).to eq(order.sort)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth + 2')).to be(true)
  end

  scenario 'offers clear role selection feedback and guards against repeated submits' do
    visit new_admin_user_path

    expect(page).to have_css('[data-user-access-target="summary"]', text: 'No roles selected')
    expect(page).to have_css('#user_email[maxlength="254"]')
    expect(page).to have_css('input[data-user-access-target="submitButton"]')

    fill_in 'Find a role', with: 'role-that-does-not-exist'
    expect(page).to have_css('[data-user-access-target="empty"]:not(.hidden)', text: /No roles match/)
  end

  scenario 'shows a dynamic review, default invitation language and theme swatch' do
    visit new_admin_user_path

    fill_in 'Email address', with: 'team@example.com'
    expect(page).to have_css('[data-user-access-target="reviewEmail"]', text: 'team@example.com')
    expect(page).to have_css('[data-user-access-target="reviewUserType"]', text: 'Employee')
    expect(find('[data-user-access-target="themeSwatch"]')[:style]).to include('background-color')
    expect(page).to have_css('[data-user-access-target="roleWarning"]:not(.hidden)')
    expect(page).to have_css('[data-user-access-target="reviewLanguage"]')
  end

  scenario 'places model-aligned email and type errors immediately below fields' do
    visit new_admin_user_path

    fill_in 'Email address', with: 'invalid-address'
    find('#user_email').send_keys(:tab)
    expect(page).to have_no_css('[data-user-access-target="emailError"]')
    expect(page).to have_no_css('#user_email_error')

    click_button 'Create user'
    expect(page).to have_css('#user_email.input-field-error')
    expect(page).to have_css('#user_email_error', text: /Email address/)
    expect(page).to have_no_css('[data-user-access-target="emailError"]')
  end

  scenario 'keeps email and the custom user-type dropdown red while invalid and focused' do
    visit new_admin_user_path
    fill_in 'Email address', with: 'not-an-email'
    page.execute_script(<<~JS)
      const select = document.getElementById('user_user_type')
      select.value = ''
      select.dispatchEvent(new Event('change', { bubbles: true }))
    JS

    click_button 'Create user'

    expect(page).to have_css('#user_email[aria-invalid="true"].input-field-error')
    expect(page).to have_css('#user_user_type[aria-invalid="true"]', visible: :all)
    expect(page).to have_css('#user_user_type_error')
    expect(page).to have_css('[data-controller="delta-select"] > button[aria-invalid="true"]')
    expect(page.evaluate_script('getComputedStyle(document.getElementById("user_email")).borderTopColor'))
      .to eq('rgb(225, 29, 72)')

    page.execute_script(<<~JS)
      document.getElementById('user_user_type').closest('[data-controller~="delta-select"]')
        .querySelector('button[data-delta-select-generated]').focus()
    JS
    color = page.evaluate_script(<<~JS)
      getComputedStyle(document.getElementById('user_user_type')
        .closest('[data-controller~="delta-select"]')
        .querySelector('button[data-delta-select-generated]')).borderTopColor
    JS
    expect(color).to eq('rgb(225, 29, 72)')
  end

  scenario 'focuses the visible dropdown when user type is the first invalid field' do
    visit new_admin_user_path
    fill_in 'Email address', with: 'valid-user@example.com'
    page.execute_script(<<~JS)
      const select = document.getElementById('user_user_type')
      select.value = ''
      select.dispatchEvent(new Event('change', { bubbles: true }))
    JS
    click_button 'Create user'

    expect(page).to have_css('#user_user_type_error')
    expect(page).to have_css('#user_user_type[aria-invalid="true"]', visible: :all)
    expect(page).to have_css('[data-controller="delta-select"] > button[aria-invalid="true"]:focus')
    expect(page.evaluate_script(<<~JS)).to be(true)
      (() => {
        const native = document.getElementById('user_user_type')
        const trigger = native.closest('[data-controller~="delta-select"]')
          .querySelector('button[data-delta-select-generated]')
        return document.activeElement === trigger && trigger.getAttribute('aria-invalid') === 'true'
      })()
    JS
  end

  scenario 'clears corrected user validation errors without hiding errors on other fields' do
    visit new_admin_user_path
    fill_in 'Email address', with: 'not-an-email'
    page.execute_script(<<~JS)
      const select = document.getElementById('user_user_type')
      select.value = ''
      select.dispatchEvent(new Event('change', { bubbles: true }))
    JS
    click_button 'Create user'

    expect(page).to have_css('#user_email_error')
    expect(page).to have_css('#user_user_type_error')

    fill_in 'Email address', with: 'corrected@example.com'
    expect(page).to have_css('#user_email[aria-invalid="false"]')
    expect(page).to have_no_css('#user_email_error')
    expect(page).to have_css('#user_user_type_error')

    page.execute_script(<<~JS)
      const select = document.getElementById('user_user_type')
      select.value = 'employee'
      select.dispatchEvent(new Event('change', { bubbles: true }))
    JS

    expect(page).to have_css('#user_user_type[aria-invalid="false"]', visible: :all)
    expect(page).to have_no_css('#user_user_type_error')
    expect(page).to have_css('[data-controller="delta-select"] > button[aria-invalid="false"]')
  end

  scenario 'edits branch access through accessible accordion checkboxes' do
    target = create(:user, username: 'Branch Employee')
    create(:organization_membership, organization:, user: target)
    branch = create(:branch, organization:, name: 'Branch Center')
    branch_role = create(:system_role, :branch, code: 'branch_assistant')

    visit edit_admin_user_path(target)
    expect(page).to have_css('#users-branches-title')
    accordion = find('section[aria-labelledby="users-branches-title"] details', text: branch.name)
    accordion.find('summary').click
    check("user_branch_role_#{branch.id}_#{branch_role.id}")
    click_button 'Save changes'

    expect(page).to have_current_path(admin_user_path(target))
    expect(page).to have_text(branch.name)
    expect(target.user_roles.active.where(branch_id: branch.id).pluck(:system_role_id)).to eq([branch_role.id])
  end

  scenario 'shows the employee role requirement only for employees' do
    visit new_admin_user_path

    expect(page).to have_css('#users-access-title [data-user-access-target="employeeRolesRequired"]:not(.hidden)')
    page.execute_script(<<~JS)
      const type = document.querySelector('#user_user_type')
      type.value = 'customer'
      type.dispatchEvent(new Event('change', { bubbles: true }))
    JS
    expect(page).to have_css(
      '#users-access-title [data-user-access-target="employeeRolesRequired"].hidden', visible: :all
    )
    expect(page).to have_css('[data-user-access-target="roleWarning"]', text: /without roles/)
    page.execute_script(<<~JS)
      const type = document.querySelector('#user_user_type')
      type.value = 'employee'
      type.dispatchEvent(new Event('change', { bubbles: true }))
    JS
    expect(page).to have_css('#users-access-title [data-user-access-target="employeeRolesRequired"]:not(.hidden)')
  end

  scenario 'does not claim an unselected user type is allowed to omit roles' do
    visit new_admin_user_path
    page.execute_script(<<~JS)
      const type = document.getElementById('user_user_type')
      type.value = ''
      type.dispatchEvent(new Event('change', { bubbles: true }))
    JS

    expect(page).to have_css('[data-user-access-target="roleWarning"].hidden', visible: :all)
  end

  scenario 'renders red required stars without browser required attributes' do
    visit new_admin_user_path

    expect(page).to have_css('label[for="user_email"] [data-required-indicator].text-rose-600', text: '*')
    expect(page).to have_css('label[for="user_user_type"] [data-required-indicator].text-rose-600', text: '*')
    expect(page).to have_css('label[for="user_theme"] [data-required-indicator].text-rose-600', text: '*')
    expect(page).to have_no_css('label[for="user_username"] [data-required-indicator]')
    expect(page).to have_no_css('form[data-controller="user-access"] [required]')
  end

  scenario 'clears the minimum-role error after selecting a valid system role' do
    visit new_admin_user_path
    fill_in 'Email address', with: 'invalid-email'
    click_button 'Create user'
    expect(page).to have_css('#user_system_role_ids_error')
    expect(page).to have_css('#user_email_error')

    role = first('input[data-role-active="true"][name="user[system_role_ids][]"]', visible: :all)
    role.check
    expect(page).to have_no_css('[data-validation-error-code="at_least_one"]')
    expect(page).to have_css('#user_email_error')
    expect(role['aria-invalid']).to eq('false')
    expect(role['aria-describedby'].to_s).not_to include('user_system_role_ids_error')

    role.uncheck
    click_button 'Create user'
    expect(page).to have_css('#user_system_role_ids_error')
  end

  scenario 'clears the minimum-role error after selecting a valid branch role' do
    branch = create(:branch, organization:, name: 'Role Repair')
    role = create(:system_role, :branch, code: 'branch_role_repair')
    visit new_admin_user_path
    fill_in 'Email address', with: 'invalid-email'
    click_button 'Create user'
    expect(page).to have_css('#user_system_role_ids_error')

    page.execute_script(<<~JS)
      const input = document.getElementById('user_branch_role_#{branch.id}_#{role.id}')
      input.checked = true
      input.dispatchEvent(new Event('change', { bubbles: true }))
    JS
    expect(page).to have_no_css('#user_system_role_ids_error')
    expect(page).to have_css('#user_email_error')
  end

  scenario 'places edit review before the single submit action at all viewports' do
    target = create(:user, username: 'Review Order')
    create(:organization_membership, user: target, organization:)
    visit edit_admin_user_path(target)
    expect(page).to have_css('form[data-controller="user-access"] input[type="submit"]', count: 1)

    [320, 390, 768, 1024, 1280, 1440].each do |width|
      page.driver.browser.manage.window.resize_to(width, 900)
      expect(page.evaluate_script(<<~JS)).to be(true)
        (() => {
          const aside = document.querySelector('form[data-controller="user-access"] aside')
          const footer = document.querySelector('form[data-controller="user-access"] footer')
          if (!aside || !footer) return false
          const order = Boolean(aside.compareDocumentPosition(footer) & Node.DOCUMENT_POSITION_FOLLOWING)
          return order && (window.innerWidth >= 1280 ||
            aside.getBoundingClientRect().top < footer.getBoundingClientRect().top)
        })()
      JS
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth + 2'))
        .to be(true)
    end
  end

  scenario 'describes the employee role group for accessible model errors' do
    visit new_admin_user_path
    fill_in 'Email address', with: 'unassigned@example.com'
    click_button 'Create user'

    expect(page).to have_css('section[aria-labelledby="users-access-title"]')
    expect(page).to have_css('#user_system_role_ids_error')
    expect(page).to have_css('section[aria-describedby="user_system_role_ids_error"]')
    expect(page.evaluate_script('document.activeElement.getAttribute("aria-invalid")')).to eq('true')
    expect(page.evaluate_script('document.activeElement.type')).to eq('checkbox')
  end

  scenario 'focuses a branch assignment group when the server rejects its selection' do
    visit new_admin_user_path
    fill_in 'Email address', with: 'invalid-branch-assignment@example.com'
    page.execute_script(<<~JS)
      const type = document.querySelector('#user_user_type')
      type.value = 'customer'
      type.dispatchEvent(new Event('change', { bubbles: true }))
      document.querySelector('input[name="user[branch_role_assignments][]"]').value = 'invalid-branch-role'
    JS
    click_button 'Create user'

    expect(page).to have_css(
      'section[data-user-access-error-group][aria-describedby="user_branch_role_assignments_error"]'
    )
    expect(page).to have_css('#user_branch_role_assignments_error')
    expect(page.evaluate_script('document.activeElement.dataset.userAccessErrorGroup !== undefined')).to be(true)
  end

  scenario 'renders field validation directly beneath the email input' do
    target = create(:user, username: 'Validation Employee')
    create(:organization_membership, organization:, user: target)

    visit edit_admin_user_path(target)
    fill_in 'Email address', with: ''
    click_button 'Save changes'

    expect(page).to have_css('#user_email.input-field-error')
    expect(page).to have_css('p[data-server-field-error]', text: /Email/i)
    expect(page).to have_css('#users-identity-title')
    expect(page.evaluate_script('document.activeElement.id')).to eq('user_email')
  end
  scenario 'deactivates a user in an accessible modal without opening another page' do
    permission = Permission.find_or_create_by!(code: 'users.destroy') do |item|
      item.name = 'Deactivate users'
      item.module_name = 'Usuarios'
      item.status = :active
    end
    SystemRolePermission.find_or_create_by!(system_role: admin.system_roles.first, permission:)
    target = create(:user, email: 'deactivate-modal@example.com')
    create(:organization_membership, organization:, user: target)

    visit admin_users_path
    find("button[data-deactivation-account='#{target.email}']").click
    expect(page).to have_css('dialog#users-deactivation-modal', visible: true)
    expect(page).to have_css('textarea[aria-required="true"]')
    click_button 'Confirm deactivation'
    expect(page).to have_css('#users-deactivation-errors', text: /Reason/i)
    fill_in 'Reason for change (required)', with: 'User access ended'
    click_button 'Confirm deactivation'

    expect(page).to have_no_css('dialog#users-deactivation-modal[open]', visible: :all)
    expect(page).to have_current_path(admin_users_path)
    expect(target.reload.organization_memberships.find_by!(organization:).account_status).to eq('deleted')
  end

  scenario 'does not blame the reason field for a failed deactivation request' do
    permission = Permission.find_or_create_by!(code: 'users.destroy') do |item|
      item.name = 'Deactivate users'
      item.module_name = 'Usuarios'
      item.status = :active
    end
    SystemRolePermission.find_or_create_by!(system_role: admin.system_roles.first, permission:)
    target = create(:user, email: 'failed-deactivation@example.com')
    create(:organization_membership, organization:, user: target)

    visit admin_users_path
    find("button[data-deactivation-account='#{target.email}']").click
    page.execute_script(<<~JS)
      document.querySelector('#users-deactivation-modal form').dispatchEvent(
        new CustomEvent('turbo:submit-end', {
          bubbles: true,
          detail: { success: false, fetchResponse: { statusCode: 403 } }
        })
      )
    JS

    expect(page).to have_css('#users-deactivation-errors', text: /could not deactivate/i)
    expect(page).to have_no_css('#users-deactivation-reason[aria-invalid="true"]')
    expect(page.evaluate_script('document.activeElement.id')).to eq('users-deactivation-errors')
    expect(target.reload.organization_memberships.find_by!(organization:).account_status).to eq('active')
  end

  scenario 'distinguishes a field validation error from a business 422 in the deactivation modal' do
    permission = Permission.find_or_create_by!(code: 'users.destroy') do |item|
      item.name = 'Deactivate users'
      item.module_name = 'Usuarios'
      item.status = :active
    end
    SystemRolePermission.find_or_create_by!(system_role: admin.system_roles.first, permission:)
    target = create(:user, email: 'invalid-transition@example.com')
    create(:organization_membership, organization:, user: target)

    visit admin_users_path
    find("button[data-deactivation-account='#{target.email}']").click
    page.execute_script(<<~JS)
      const errors = document.querySelector('#users-deactivation-errors')
      const form = document.querySelector('#users-deactivation-modal form')
      errors.textContent = 'Business rule prevents deactivation'
      form.dispatchEvent(new CustomEvent('turbo:submit-end', {
        bubbles: true, detail: { success: false, fetchResponse: { statusCode: 422 } }
      }))
    JS
    expect(page).to have_no_css('#users-deactivation-reason[aria-invalid="true"]')
    expect(page.evaluate_script('document.activeElement.id')).to eq('users-deactivation-errors')

    page.execute_script(<<~JS)
      const errors = document.querySelector('#users-deactivation-errors')
      const marker = document.createElement('span')
      marker.dataset.deactivationReasonError = ''
      marker.hidden = true
      errors.append(marker)
      document.querySelector('#users-deactivation-modal form').dispatchEvent(
        new CustomEvent('turbo:submit-end', {
          bubbles: true, detail: { success: false, fetchResponse: { statusCode: 422 } }
        })
      )
    JS
    expect(page).to have_css('#users-deactivation-reason[aria-invalid="true"]')
    expect(page.evaluate_script('document.activeElement.id')).to eq('users-deactivation-reason')
  end

  scenario 'centers the deactivation dialog within a compact mobile viewport' do
    permission = Permission.find_or_create_by!(code: 'users.destroy') do |item|
      item.name = 'Deactivate users'
      item.module_name = 'Usuarios'
      item.status = :active
    end
    SystemRolePermission.find_or_create_by!(system_role: admin.system_roles.first, permission:)
    target = create(:user, email: 'mobile-deactivation@example.com')
    create(:organization_membership, organization:, user: target)
    page.driver.browser.manage.window.resize_to(390, 420)

    visit admin_users_path
    find("button[data-deactivation-account='#{target.email}']").click
    expect(page).to have_css('dialog#users-deactivation-modal[open]', visible: true)

    layout = page.evaluate_script(<<~JS)
      (() => {
        const dialog = document.getElementById('users-deactivation-modal')
        const rect = dialog.getBoundingClientRect()
        const viewport = window.visualViewport
        const centerX = viewport.offsetLeft + viewport.width / 2
        const centerY = viewport.offsetTop + viewport.height / 2
        return {
          horizontalOffset: Math.abs((rect.left + rect.right) / 2 - centerX),
          verticalOffset: Math.abs((rect.top + rect.bottom) / 2 - centerY),
          fitsViewport: rect.left >= 0 && rect.right <= viewport.width + 2 &&
            rect.top >= 0 && rect.bottom <= viewport.height + 2,
          scrollable: dialog.scrollHeight <= dialog.clientHeight || getComputedStyle(dialog).overflowY === 'auto'
        }
      })()
    JS

    expect(layout['horizontalOffset']).to be < 3
    expect(layout['verticalOffset']).to be < 3
    expect(layout['fitsViewport']).to be(true)
    expect(layout['scrollable']).to be(true)
    click_button 'Cancel'
    expect(target.reload.organization_memberships.find_by!(organization:).account_status).to eq('active')
  end

  scenario 'opens deactivation from details and restores keyboard focus on cancellation' do
    permission = Permission.find_or_create_by!(code: 'users.destroy') do |item|
      item.name = 'Deactivate users'
      item.module_name = 'Usuarios'
      item.status = :active
    end
    SystemRolePermission.find_or_create_by!(system_role: admin.system_roles.first, permission:)
    target = create(:user, email: 'details-deactivation@example.com')
    create(:organization_membership, organization:, user: target)

    visit admin_user_path(target)
    find("button[data-deactivation-account='#{target.email}']").click
    expect(page).to have_css('dialog#users-deactivation-modal[open]', visible: true)

    find('#users-deactivation-reason').send_keys(:escape)

    expect(page).to have_no_css('dialog#users-deactivation-modal[open]', visible: :all)
    expect(page).to have_current_path(admin_user_path(target))
    expect(page.evaluate_script('document.activeElement.dataset.deactivationAccount')).to eq(target.email)
    expect(target.reload.organization_memberships.find_by!(organization:).account_status).to eq('active')
  end

  scenario 'presents accessible status actions on narrow screens' do
    role = admin.system_roles.first
    permission = Permission.find_or_create_by!(code: 'users.suspend') do |item|
      item.name = 'Suspend users'
      item.module_name = 'Usuarios'
      item.status = :active
    end
    SystemRolePermission.find_or_create_by!(system_role: role, permission:)
    target = create(:user, username: 'Status Employee')
    create(:organization_membership, organization:, user: target)
    page.driver.browser.manage.window.resize_to(390, 844)

    visit edit_admin_user_status_path(target, transition: 'suspended')
    expect(page).to have_css('label[for="reason"]')
    expect(page).to have_css('label[for="review_at"]')
    expect(page).to have_css('textarea#reason')
    expect(page).to have_no_css('textarea#reason[required]', visible: :all)
    expect(page).to have_no_css('input[type="radio"]', visible: :all)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth + 2')).to be(true)
  end
end
