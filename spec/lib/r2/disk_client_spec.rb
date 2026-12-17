require 'rails_helper'

RSpec.describe R2::DiskClient do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant) }
  let(:client) { described_class.new(tenant:) }
  let(:stored_path) { R2.disk_root.join(tenant.id.to_s, 'photos/truck.jpg') }

  describe '#upload' do
    it 'saves the file in the folder of the tenant without the R2 configured' do
      key = client.upload(key: 'photos/truck.jpg', io: StringIO.new('image-bytes'), content_type: 'image/jpeg')

      expect(key).to eq('photos/truck.jpg')
      expect(File.binread(stored_path)).to eq('image-bytes')
      expect(described_class.content_type(stored_path)).to eq('image/jpeg')
      expect(R2::Account.count).to eq(0)
    end

    it 'refuses a key that leaves the folder of the tenant' do
      expect { client.upload(key: '../other/truck.jpg', io: StringIO.new('x'), content_type: 'image/jpeg') }
        .to raise_error(R2::RequestError, 'O nome do arquivo ../other/truck.jpg não é válido para o Cloudflare R2.')
    end
  end

  context 'with a stored file' do
    before { client.upload(key: 'photos/truck.jpg', io: StringIO.new('image-bytes'), content_type: 'image/jpeg') }

    it 'deletes the file' do
      client.delete(key: 'photos/truck.jpg')

      expect(stored_path).not_to exist
      expect(Pathname("#{stored_path}.content_type")).not_to exist
    end

    it 'finds the file by the token of its url only for its tenant' do
      token = client.url(key: 'photos/truck.jpg').delete_prefix('/r2_files/')

      expect(described_class.find(token, tenant:))
        .to have_attributes(content: 'image-bytes', content_type: 'image/jpeg', filename: 'truck.jpg')
      expect(described_class.find(token, tenant: other_tenant)).to be_nil
      expect(described_class.find('forged-token', tenant:)).to be_nil
    end

    it 'stops finding the file when the url expires' do
      token = client.url(key: 'photos/truck.jpg', expires_in: 5.minutes).delete_prefix('/r2_files/')

      travel_to(6.minutes.from_now) do
        expect(described_class.find(token, tenant:)).to be_nil
      end
    end
  end
end
