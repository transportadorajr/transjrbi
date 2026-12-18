require 'rails_helper'

RSpec.describe Gallery::FolderForCommand do
  let(:tenant) { create(:tenant) }
  let(:maintenance_order) { create(:maintenance_order, tenant:, number: 42) }

  it 'creates the folder of the order inside the maintenance folder' do
    folder = nil

    expect { folder = described_class.call(maintenance_order) }.to change(Gallery::Folder, :count).by(2)

    expect(folder).to have_attributes(tenant:, owner: maintenance_order, name: 'OS 42', path: 'manutencao/os-42')
    expect(folder.parent).to have_attributes(tenant:, key: 'maintenance', name: 'Manutenção', path: 'manutencao', parent: nil)
  end

  it 'leaves the folder on the order' do
    folder = described_class.call(maintenance_order)

    expect(maintenance_order.gallery_folder).to eq(folder)
  end

  it 'returns the existing folder when called again' do
    folder = described_class.call(maintenance_order)

    expect { expect(described_class.call(maintenance_order.reload)).to eq(folder) }.not_to change(Gallery::Folder, :count)
  end

  it 'shares the maintenance folder among the orders of the tenant' do
    first = described_class.call(maintenance_order)
    second = described_class.call(create(:maintenance_order, tenant:, number: 43))

    expect(second.parent).to eq(first.parent)
    expect(second.path).to eq('manutencao/os-43')
  end

  it 'keeps the maintenance folder of each tenant apart' do
    first = described_class.call(maintenance_order)
    second = described_class.call(create(:maintenance_order, number: 42))

    expect(second.parent).not_to eq(first.parent)
    expect(Gallery::Folder.where(key: 'maintenance').count).to eq(2)
  end
end
