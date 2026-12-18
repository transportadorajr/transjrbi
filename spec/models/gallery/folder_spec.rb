require 'rails_helper'

RSpec.describe Gallery::Folder do
  let(:tenant) { create(:tenant) }

  it 'builds the path from the parent path and the name' do
    root = create(:gallery_folder, tenant:, name: 'Manutenção')
    folder = create(:gallery_folder, tenant:, parent: root, name: 'OS 12')

    expect(root.path).to eq('manutencao')
    expect(folder.path).to eq('manutencao/os-12')
  end

  it 'keeps the path when the folder is renamed' do
    folder = create(:gallery_folder, tenant:, name: 'OS 12')

    folder.update!(name: 'OS 13')

    expect(folder.reload.path).to eq('os-12')
  end

  it 'does not repeat a name inside the same folder' do
    root = create(:gallery_folder, tenant:, name: 'Manutenção')
    create(:gallery_folder, tenant:, parent: root, name: 'OS 12')

    expect(build(:gallery_folder, tenant:, parent: root, name: 'OS 12')).not_to be_valid
    expect(build(:gallery_folder, tenant:, name: 'OS 12')).to be_valid
    expect(build(:gallery_folder, name: 'Manutenção')).to be_valid
  end

  it 'does not repeat a root name of the tenant' do
    create(:gallery_folder, tenant:, name: 'Manutenção')

    expect(build(:gallery_folder, tenant:, name: 'Manutenção')).not_to be_valid
  end

  it 'allows a single folder per owner' do
    order = create(:maintenance_order, tenant:)
    create(:gallery_folder, tenant:, owner: order)

    expect(build(:gallery_folder, tenant:, owner: order)).not_to be_valid
  end

  it 'refuses a parent of another tenant' do
    parent = create(:gallery_folder)

    folder = build(:gallery_folder, tenant:, parent:)

    expect(folder).not_to be_valid
    expect(folder.errors[:parent]).to be_present
  end
end
