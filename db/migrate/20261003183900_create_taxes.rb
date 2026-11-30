# frozen_string_literal: true

class CreateTaxes < ActiveRecord::Migration[8.1]
  def change
    create_table :taxes do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :country, null: false, foreign_key: true
      t.references :sat_tax, foreign_key: true
      t.references :sat_tax_rate, foreign_key: true
      t.string :code, limit: 50, null: false
      t.string :name, limit: 100, null: false
      t.text :description
      t.string :tax_type, null: false, default: 'transfer'
      t.string :factor_type, null: false, default: 'rate'
      t.decimal :rate, precision: 14, scale: 6
      t.boolean :price_included, null: false, default: false
      t.integer :priority, null: false, default: 1
      t.date :valid_from
      t.date :valid_to
      t.boolean :status, null: false, default: true
      t.timestamp :deleted_at
      t.timestamps
    end

    add_index :taxes, %i[organization_id id], unique: true
    add_index :taxes, 'organization_id, lower(code)', unique: true,
              where: 'deleted_at IS NULL', name: 'idx_taxes_org_code'
    add_index :taxes, :deleted_at
    add_check_constraint :taxes, "tax_type IN ('transfer', 'withheld')", name: 'chk_taxes_type'
    add_check_constraint :taxes, "factor_type IN ('rate', 'quota', 'exempt')", name: 'chk_taxes_factor'
    add_check_constraint :taxes, "((factor_type = 'exempt' AND rate IS NULL) OR " \
                                 "(factor_type <> 'exempt' AND rate IS NOT NULL AND rate >= 0))",
                         name: 'chk_taxes_rate'
    add_check_constraint :taxes, 'priority >= 0', name: 'chk_taxes_priority'
    add_check_constraint :taxes, 'valid_to IS NULL OR valid_from IS NULL OR valid_to >= valid_from',
                         name: 'chk_taxes_validity'
  end
end
