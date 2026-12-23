require 'rails_helper'

RSpec.describe Atua::Session do
  let!(:tenant) { create(:tenant) }
  let(:configuration) { Atua::Configuration.new(base_url: 'http://localhost:4567/adm', username: 'transjr', password: 'secret') }

  describe '.store' do
    it 'keeps a single encrypted session per tenant' do
      described_class.store(tenant, configuration, { 'PHPSESSID' => 'first-session' })
      expect { described_class.store(tenant, configuration, { 'PHPSESSID' => 'second-session' }) }.not_to change(described_class, :count).from(1)

      raw = described_class.connection.select_value('SELECT cookies FROM atua_sessions')
      expect(raw).not_to include('second-session')
      expect(described_class.cookies_for(tenant, configuration)).to eq('PHPSESSID' => 'second-session')
    end
  end

  describe '.cookies_for' do
    before { create(:atua_session, tenant:) }

    it 'returns the cookies of the same address and user' do
      expect(described_class.cookies_for(tenant, configuration)).to eq('PHPSESSID' => 'stored123')
    end

    it 'returns nothing for another tenant, address or user' do
      other_url = Atua::Configuration.new(base_url: 'http://localhost:9999/adm', username: 'transjr', password: 'secret')
      other_user = Atua::Configuration.new(base_url: 'http://localhost:4567/adm', username: 'other', password: 'secret')

      expect(described_class.cookies_for(create(:tenant), configuration)).to eq({})
      expect(described_class.cookies_for(tenant, other_url)).to eq({})
      expect(described_class.cookies_for(tenant, other_user)).to eq({})
    end
  end

  describe '.discard' do
    let!(:other) { create(:atua_session) }

    before { create(:atua_session, tenant:) }

    it 'removes only the session of the tenant' do
      described_class.discard(tenant)

      expect(described_class.all).to contain_exactly(other)
    end
  end

  describe 'validations' do
    before { create(:atua_session, tenant:) }

    it 'allows a single session per tenant' do
      expect(build(:atua_session, tenant:)).not_to be_valid
    end
  end
end
