require 'rails_helper'

RSpec.describe Product, type: :model do
  describe 'validations' do
    it 'is valid with valid attributes' do
      product = build(:product)
      expect(product).to be_valid
    end

    it 'requires an organization' do
      product = build(:product, organization: nil)
      expect(product).not_to be_valid
      expect(product.errors[:organization]).to be_present
    end

    it 'allows the same code in different organizations' do
      create(:product, code: 'SHARED-CODE')
      expect(build(:product, code: 'SHARED-CODE')).to be_valid
    end

    it 'stores organization ownership with a database foreign key' do
      expect(Product.columns_hash.fetch('organization_id').null).to be(false)
      keys = ActiveRecord::Base.connection.foreign_keys(:products)
      expect(keys.map(&:to_table)).to include('organizations')
    end

    it 'requires a code' do
      product = build(:product, code: nil)
      expect(product).not_to be_valid
      expect(product.errors[:code]).to include("can't be blank")
    end

    it 'requires a unique code' do
      existing = create(:product, code: 'duplicate')
      product = build(:product, organization: existing.organization, code: 'duplicate')
      expect(product).not_to be_valid
      expect(product.errors[:code]).to include('has already been taken')
    end

    it 'requires code to match alphanumeric format' do
      product = build(:product, code: 'Invalid Code!@#')
      expect(product).not_to be_valid
      expect(product.errors[:code]).to include('is invalid')
    end

    it 'requires code to be at most 50 characters' do
      product = build(:product, code: 'a' * 51)
      expect(product).not_to be_valid
      expect(product.errors[:code]).to include('is too long (maximum 50 characters)')
    end

    it 'requires a name' do
      product = build(:product, name: nil)
      expect(product).not_to be_valid
      expect(product.errors[:name]).to include("can't be blank")
    end

    it 'requires name to be at most 100 characters' do
      product = build(:product, name: 'a' * 101)
      expect(product).not_to be_valid
      expect(product.errors[:name]).to include('is too long (maximum 100 characters)')
    end

    it 'requires a price' do
      product = build(:product, price: nil)
      expect(product).not_to be_valid
      expect(product.errors[:price]).to include("can't be blank")
    end

    it 'requires price to be non-negative' do
      product = build(:product, price: -1)
      expect(product).not_to be_valid
    end

    it 'does not store branch inventory in product attributes' do
      product = build(:product)
      expect(product).not_to respond_to(:stock, :min_stock, :max_stock)
    end

    it 'allows sku to be nil' do
      product = build(:product, sku: nil)
      expect(product).to be_valid
    end

    it 'requires sku to be unique when present' do
      existing = create(:product, sku: 'SKU-001')
      product = build(:product, organization: existing.organization, sku: 'SKU-001')
      expect(product).not_to be_valid
      expect(product.errors[:sku]).to include('has already been taken')
    end

    it 'allows barcode to be nil' do
      product = build(:product, barcode: nil)
      expect(product).to be_valid
    end

    it 'requires barcode to be unique when present' do
      existing = create(:product, barcode: '123456789012')
      product = build(:product, organization: existing.organization, barcode: '123456789012')
      expect(product).not_to be_valid
      expect(product.errors[:barcode]).to include('has already been taken')
    end

    it 'allows image_url to be blank' do
      product = build(:product, image_url: nil)
      expect(product).to be_valid
    end

    it 'accepts valid slug format' do
      product = build(:product, slug: 'my-product-slug')
      expect(product).to be_valid
    end

    it 'rejects invalid slug format' do
      product = build(:product, slug: 'invalid slug')
      expect(product).not_to be_valid
    end

    it 'validates position is non-negative integer' do
      product = build(:product, position: -1)
      expect(product).not_to be_valid
    end

    it 'accepts true for featured' do
      product = build(:product, featured: true)
      expect(product).to be_valid
    end

    it 'accepts false for featured' do
      product = build(:product, featured: false)
      expect(product).to be_valid
    end

    it 'validates view_count is non-negative integer' do
      product = build(:product, view_count: -1)
      expect(product).not_to be_valid
    end
  end

  it 'allows only one product to claim a concurrently scanned barcode in an organization', :concurrent_db do
    organization = create(:organization)
    code = '0012345678905'
    products = Array.new(2) { build(:product, organization:, barcode: code) }
    start = Queue.new
    ready = Queue.new
    workers = products.map do |product|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          start.pop
          product.save!
          :saved
        rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
          :conflict
        end
      end
    end
    workers.size.times { ready.pop }
    workers.size.times { start << true }

    expect(workers.map(&:value)).to contain_exactly(:saved, :conflict)
    expect(organization.products.where(barcode: code).sole.product_barcodes.where(value: code).sole).to be_primary
  end

  describe 'defaults' do
    it 'defaults new records to active status' do
      product = Product.new(code: 'TEST', name: 'Test', price: 10)
      expect(product.status).to eq('active')
    end

    it 'does not override an explicitly set status' do
      product = Product.new(code: 'TEST', name: 'Test', price: 10, status: 'inactive')
      expect(product.status).to eq('inactive')
    end

    it 'defaults position to 0' do
      product = Product.new(code: 'TEST', name: 'Test', price: 10)
      expect(product.position).to eq(0)
    end

    it 'defaults view_count to 0' do
      product = Product.new(code: 'TEST', name: 'Test', price: 10)
      expect(product.view_count).to eq(0)
    end

    it 'defaults featured to false' do
      product = Product.new(code: 'TEST', name: 'Test', price: 10)
      expect(product.featured).to eq(false)
    end
  end

  describe 'scopes' do
    before do
      create_list(:product, 2, status: 'active')
      create_list(:product, 1, status: 'inactive')
      create(:product, deleted_at: Time.current)
    end

    it 'available returns active products' do
      expect(Product.available.count).to eq(2)
    end

    it 'not_deleted excludes soft-deleted products' do
      expect(Product.not_deleted.count).to eq(3)
    end

    it 'featured returns products with featured=true' do
      create(:product, featured: true)
      create(:product, featured: false)
      expect(Product.featured.count).to eq(1)
    end

    it 'by_slug returns product with given slug' do
      product = create(:product, slug: 'unique-slug')
      result = Product.by_slug('unique-slug')
      expect(result).to eq([product])
    end

    it 'sorted_by_position orders by position then name' do
      Product.delete_all
      p1 = create(:product, position: 2, name: 'C')
      p2 = create(:product, position: 1, name: 'A')
      p3 = create(:product, position: 1, name: 'B')
      ordered = Product.sorted_by_position.to_a
      expect(ordered).to eq([p2, p3, p1])
    end
  end

  describe '#increment_view_count!' do
    it 'increments the view_count by 1' do
      product = create(:product, view_count: 5)
      product.increment_view_count!
      expect(product.reload.view_count).to eq(6)
    end
  end

  describe '#set_slug' do
    it 'generates slug from name before validation' do
      product = Product.new(code: 'TEST', name: 'My Product Name', price: 10)
      product.valid?
      expect(product.slug).to eq('my-product-name')
    end
  end

  describe 'conditional callbacks and validations' do
    it 'sets featured to false when the value is nil' do
      product = build(:product, featured: nil)

      product.send(:set_defaults)

      expect(product.featured).to be(false)
    end

    it 'preserves an existing slug' do
      product = build(:product, name: 'Product Name', slug: 'custom-slug')

      product.send(:set_slug)

      expect(product.slug).to eq('custom-slug')
    end
  end
  describe 'category assignment and product identifier namespace' do
    let(:organization) { create(:organization) }

    it 'blocks assigning inactive categories but retains an already assigned inactive category' do
      category = create(:category, organization:, status: :active)
      existing = create(:product, organization:, category:)
      category.update!(status: :inactive)
      expect(build(:product, organization:, category:)).not_to be_valid
      expect(existing.update(name: 'Preserved historical category')).to be(true)
    end

    it 'rejects categories belonging to another organization' do
      category = create(:category, organization: create(:organization))
      expect(build(:product, organization:, category:)).not_to be_valid
    end

    it 'rejects a new code that shadows another product slug' do
      create(:product, organization:, code: 'FIRST-CODE', slug: 'shared-code')
      candidate = build(:product, organization:, code: 'SHARED-CODE', slug: 'second-product')
      expect(candidate).not_to be_valid
      expect(candidate.errors[:code]).to be_present
    end

    it 'avoids generating a slug that collides with an existing product code' do
      create(:product, organization:, code: 'COFFEE', slug: 'first')
      candidate = build(:product, organization:, name: 'Coffee', slug: nil)
      expect(candidate).to be_valid
      expect(candidate.slug).not_to eq('coffee')
    end
  end

  describe 'catalog identifiers and historical tracking' do
    let(:organization) { create(:organization) }

    it 'validates a printable primary barcode with at most 100 characters' do
      product = build(:product, organization:, barcode: "bad\nbarcode")
      expect(product).not_to be_valid
      expect(product.errors[:barcode]).to be_present
      product.barcode = 'B' * 101
      expect(product).not_to be_valid
      expect(product.errors[:barcode]).to be_present
    end

    it 'does not accept a product SKU already assigned to a variant in the tenant' do
      parent = create(:product, organization:)
      parent.product_variants.create!(name: 'Large', sku: 'SHARED-SKU')
      product = build(:product, organization:, sku: 'shared-sku')
      expect(product).not_to be_valid
      expect(product.errors[:sku]).to be_present
    end

    it 'does not accept a variant SKU already assigned to a product' do
      parent = create(:product, organization:, sku: 'SHARED-VARIANT-SKU')
      variant = parent.product_variants.build(name: 'Variant', sku: 'shared-variant-sku')
      expect(variant).not_to be_valid
      expect(variant.errors[:sku]).to be_present
    end

    it 'allows tracking changes before operation and blocks them when there is stock' do
      product = create(:product, organization:, tracking_mode: 'none')
      expect(product.update(tracking_mode: 'lot')).to be(true)
      create(:inventory, organization:, product:, stock: 3)
      expect(product.update(tracking_mode: 'serial')).to be(false)
      expect(product.errors[:tracking_mode]).to be_present
      expect(product.reload.tracking_mode).to eq('lot')
    end

    it 'enforces case-insensitive product codes at the database level' do
      create(:product, organization:, code: 'CASE-DB-1')
      expect do
        # Explicitly verify the database constraint, independent of model validators.
        # rubocop:disable-next Rails/SkipsModelValidations
        Product.insert_all!([{ organization_id: organization.id, code: 'case-db-1',
                               name: 'Duplicate code', price: 1, cost: 0,
                               created_at: Time.current, updated_at: Time.current }])
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it 'enforces case-insensitive SKU uniqueness for active variants at the database level' do
      product = create(:product, organization:)
      first = product.product_variants.create!(name: 'Original', sku: 'VARIANT-SKU-1')
      duplicate = product.product_variants.create!(name: 'Other', sku: 'VARIANT-SKU-2')

      expect do
        ProductVariant.transaction(requires_new: true) do
          # Database integrity test: bypass model validation on purpose.
          # rubocop:disable-next Rails/SkipsModelValidations
          duplicate.update_columns(sku: first.sku.downcase)
        end
      end.to raise_error(ActiveRecord::RecordNotUnique)
      expect(duplicate.reload.sku).to eq('VARIANT-SKU-2')
    end

    it 'enforces case-insensitive canonical barcodes at the database level' do
      first = create(:product, organization:, barcode: 'FIRST-BAR-1')
      first.update!(barcode: 'FIRST-BAR-2')
      other = create(:product, organization:)
      expect do
        # Explicitly verify the database constraint, independent of model validators.
        # rubocop:disable-next Rails/SkipsModelValidations
        ProductBarcode.insert_all!([{ organization_id: organization.id, product_id: other.id,
                                      value: 'first-bar-2', symbology: 'code128',
                                      created_at: Time.current, updated_at: Time.current }])
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  it 'retains a valid SAT unit on a product' do
    key = create(:sat_unit_key)
    product = create(:product, sat_unit_key: key)

    expect(product.reload.sat_unit_key).to eq(key)
  end

  it 'rejects a product SKU already held by a new variant on that product' do
    product = build(:product, sku: 'SHARED-SKU')
    product.product_variants.build(name: 'Blue', sku: 'shared-sku')

    expect(product).not_to be_valid
    expect(product.errors.of_kind?(:sku, :taken)).to be(true)
  end
end
