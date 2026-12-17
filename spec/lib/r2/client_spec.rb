require 'rails_helper'

RSpec.describe R2::Client do
  let(:tenant) { create(:tenant) }
  let(:object_url) { 'https://0123456789abcdef0123456789abcdef.r2.cloudflarestorage.com/river-images/photos/truck.jpg' }

  describe '.for' do
    it 'saves on disk outside production' do
      expect(described_class.for(tenant)).to be_a(R2::DiskClient)
    end

    it 'calls the R2 when the disk is off' do
      allow(Rails.configuration.x.r2).to receive(:service).and_return(nil)

      expect(described_class.for(tenant)).to be_a(described_class)
    end
  end

  context 'with the account and the credentials' do
    before do
      create(:r2_account, tenant:)
      stub_r2_credentials
    end

    it 'uploads the file to the bucket of the tenant' do
      request = stub_request(:put, object_url)
        .with(body: 'image-bytes', headers: { 'Content-Type' => 'image/jpeg' }) { |req| req.headers['Authorization'].include?('Credential=r2-access-key/') }

      key = described_class.new(tenant:).upload(key: 'photos/truck.jpg', io: StringIO.new('image-bytes'), content_type: 'image/jpeg')

      expect(key).to eq('photos/truck.jpg')
      expect(request).to have_been_requested
    end

    it 'deletes the file from the bucket' do
      request = stub_request(:delete, object_url).to_return(status: 204)

      described_class.new(tenant:).delete(key: 'photos/truck.jpg')

      expect(request).to have_been_requested
    end

    it 'signs a temporary url to read the file' do
      url = described_class.new(tenant:).url(key: 'photos/truck.jpg', expires_in: 5.minutes)

      expect(url).to start_with("#{object_url}?")
      expect(url).to include('X-Amz-Expires=300', 'X-Amz-Credential=r2-access-key')
    end

    it 'raises a request error when the R2 refuses the upload' do
      stub_request(:put, object_url).to_return(status: 403, body: '<Error><Code>AccessDenied</Code><Message>Access Denied</Message></Error>')

      expect { described_class.new(tenant:).upload(key: 'photos/truck.jpg', io: StringIO.new('x'), content_type: 'image/jpeg') }
        .to raise_error(R2::RequestError, 'A requisição para o Cloudflare R2 do arquivo photos/truck.jpg falhou: Access Denied.')
    end

    it 'never shows the credentials when inspected' do
      inspected = described_class.new(tenant:).inspect

      expect(inspected).to include('credentials=[FILTERED]')
      expect(inspected).not_to include('r2-secret-key')
    end
  end

  context 'without the account of the tenant' do
    before do
      create(:r2_account)
      stub_r2_credentials
    end

    it 'raises a configuration error' do
      expect { described_class.new(tenant:).url(key: 'photos/truck.jpg') }
        .to raise_error(R2::ConfigurationError, /falta a conta ou o bucket/)
    end
  end

  context 'without the credentials' do
    before do
      create(:r2_account, tenant:)
      stub_r2_credentials(access_key_id: nil)
    end

    it 'raises a configuration error' do
      expect { described_class.new(tenant:).url(key: 'photos/truck.jpg') }
        .to raise_error(R2::ConfigurationError, 'Configuração do Cloudflare R2 incompleta: falta r2.access_key_id nas credentials.')
    end
  end
end
