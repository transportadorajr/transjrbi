require 'rails_helper'
require Rails.root.join('db/migrate/20261204194631_make_empty_legs_resource_writable')

RSpec.describe MakeEmptyLegsResourceWritable do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:empty_legs) { create(:resource, name: 'Deslocamento vazio', slug: 'empty_legs', writable: false) }
  let!(:manifests) { create(:resource, name: 'Manifestos', slug: 'manifests', writable: false) }

  it 'lets the empty legs be granted with write access' do
    migration.up

    expect(empty_legs.reload.writable).to be(true)
    expect(manifests.reload.writable).to be(false)
  end

  it 'makes the empty legs read only again when rolling back' do
    migration.up
    migration.down

    expect(empty_legs.reload.writable).to be(false)
  end
end
