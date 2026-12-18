require 'rails_helper'

RSpec.describe Gallery::UploadCommand do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, tenant:) }
  let(:folder) { create(:gallery_folder, tenant:, name: 'OS 7') }
  let(:client) { R2::Client.for(tenant) }
  let(:io) { File.open(file_fixture('gallery/truck.jpg')) }

  after { io.close }

  it 'saves the file in the folder and records it' do
    item = nil

    expect do
      item = described_class.call(folder:, io:, filename: 'Foto do freio (1).JPG', content_type: 'image/jpeg', client:, uploaded_by: user)
    end.to change(Gallery::Item, :count).by(1)

    expect(item).to have_attributes(tenant:, folder:, uploaded_by: user, filename: 'Foto do freio (1).JPG', content_type: 'image/jpeg',
                                    byte_size: file_fixture('gallery/truck.jpg').size)
    expect(item.key).to match(%r{\Aos-7/\h{8}-\h{4}-\h{4}-\h{4}-\h{12}-foto-do-freio-1\.jpg\z})
    expect(client.path_for(item.key).binread).to eq(file_fixture('gallery/truck.jpg').binread)
  end

  it 'removes the saved file when the record cannot be saved' do
    allow(client).to receive(:delete).and_call_original
    allow(SecureRandom).to receive(:uuid).and_return('fixed')
    create(:gallery_item, folder:, key: 'os-7/fixed-truck.jpg')

    expect do
      described_class.call(folder:, io:, filename: 'truck.jpg', content_type: 'image/jpeg', client:)
    end.to raise_error(ActiveRecord::RecordInvalid)

    expect(client).to have_received(:delete).with(key: 'os-7/fixed-truck.jpg')
    expect(client.path_for('os-7/fixed-truck.jpg')).not_to exist
  end

  it 'names the file in the bucket even when the name has no letters' do
    item = described_class.call(folder:, io:, filename: '###.jpeg', content_type: 'image/jpeg', client:)

    expect(item.key).to end_with('-file.jpeg')
  end
end
