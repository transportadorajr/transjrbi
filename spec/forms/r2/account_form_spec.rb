require 'rails_helper'

RSpec.describe R2::AccountForm do
  let(:tenant) { create(:tenant) }

  describe '#save' do
    it 'creates the account with the account id and the bucket' do
      form = described_class.for_tenant(tenant)
      form.assign_attributes(account_id: ' 0123456789abcdef0123456789abcdef ', bucket: ' river-images ')

      expect { expect(form.save).to be(true) }.to change(R2::Account, :count).by(1)
      expect(tenant.reload.r2_account).to have_attributes(account_id: '0123456789abcdef0123456789abcdef', bucket: 'river-images')
    end

    it 'requires the account id and the bucket' do
      form = described_class.for_tenant(tenant)

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('ID da conta Cloudflare não pode ficar em branco', 'Bucket não pode ficar em branco')
    end

    it 'rejects an account id and a bucket out of the R2 format' do
      form = described_class.for_tenant(tenant)
      form.assign_attributes(account_id: 'my-account', bucket: 'River_Images')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('ID da conta Cloudflare não é válido', 'Bucket não é válido')
    end

    context 'with a stored account' do
      let!(:account) { create(:r2_account, tenant:, bucket: 'old-bucket') }

      it 'loads and updates the stored account' do
        form = described_class.for_tenant(tenant)

        expect(form.account_id).to eq(account.account_id)

        form.bucket = 'new-bucket'

        expect { expect(form.save).to be(true) }.not_to change(R2::Account, :count)
        expect(account.reload.bucket).to eq('new-bucket')
      end
    end
  end
end
