require 'rails_helper'

RSpec.describe Gallery::DestroyItemCommand do
  let(:tenant) { create(:tenant) }
  let(:folder) { create(:gallery_folder, tenant:) }
  let(:client) { R2::Client.for(tenant) }
  let!(:item) { create(:gallery_item, folder:, key: "#{folder.path}/foto.jpg") }

  before { client.upload(key: item.key, io: StringIO.new('photo'), content_type: 'image/jpeg') }

  it 'removes the file from the bucket and the record' do
    expect { described_class.call(item, client:) }.to change(Gallery::Item, :count).by(-1)

    expect(client.path_for(item.key)).not_to exist
  end

  it 'keeps the record when the bucket refuses the removal' do
    allow(client).to receive(:delete).and_raise(R2::RequestError, 'falhou')

    expect { described_class.call(item, client:) }.to raise_error(R2::RequestError)

    expect(Gallery::Item.exists?(item.id)).to be(true)
  end
end
