# frozen_string_literal: true

class CreateTranslationBackups < ActiveRecord::Migration[8.1]
  ACTIONS = %w[view sync import export history restore].freeze

  def up
    create_backup_table
    add_column :translates, :yaml_digest, :string
    seed_permissions
    provision_protected_roles
  end

  def down
    remove_column :translates, :yaml_digest
    drop_table :translation_backups
  end

  private

  def create_backup_table
    create_table :translation_backups do |t|
      t.references :language, null: false, foreign_key: true
      t.references :requested_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :kind, null: false
      t.string :status, null: false, default: 'queued'
      t.text :yaml_content
      t.string :checksum
      t.jsonb :counts, null: false, default: {}
      t.jsonb :previous_values, null: false, default: {}
      t.string :error_code
      t.datetime :finished_at
      t.datetime :deleted_at
      t.timestamps
    end
    add_pending_index
  end

  def add_pending_index
    add_index :translation_backups, :language_id, unique: true,
                                                 where: "status IN ('queued', 'running') AND deleted_at IS NULL",
                                                 name: 'index_translation_backups_one_pending'
  end

  def seed_permissions
    ACTIONS.each do |action|
      code = connection.quote("languages.translations.#{action}")
      label = connection.quote("#{action.humanize} Traducciones")
      execute <<~SQL.squish
        INSERT INTO permissions (code, name, module_name, description, status, created_at, updated_at)
        VALUES (#{code}, #{label}, 'Idiomas', #{label}, 'active', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
        ON CONFLICT (code) DO NOTHING
      SQL
    end
  end

  def provision_protected_roles
    execute <<~SQL.squish
      WITH granted AS (#{grant_permissions_sql})
      INSERT INTO system_role_permission_audit_events
        (system_role_id, added_permission_codes, removed_permission_codes, source, created_at)
      SELECT granted.system_role_id, jsonb_agg(permissions.code ORDER BY permissions.code),
             '[]'::jsonb, 'system', CURRENT_TIMESTAMP
      FROM granted JOIN permissions ON permissions.id = granted.permission_id
      GROUP BY granted.system_role_id
    SQL
  end

  def grant_permissions_sql
    codes = ACTIONS.map { |action| connection.quote("languages.translations.#{action}") }.join(', ')
    <<~SQL.squish
      INSERT INTO system_role_permissions (system_role_id, permission_id, created_at, updated_at)
      SELECT roles.id, permissions.id, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM system_roles roles CROSS JOIN permissions
      WHERE roles.code IN ('administrator', 'super_admin')
        AND roles.role_type = 'system' AND roles.status = 'active' AND roles.deleted_at IS NULL
        AND permissions.code IN (#{codes})
        AND permissions.status = 'active' AND permissions.deleted_at IS NULL
      ON CONFLICT (system_role_id, permission_id) DO NOTHING
      RETURNING system_role_id, permission_id
    SQL
  end
end
