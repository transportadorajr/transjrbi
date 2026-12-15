require 'rails_helper'

describe HostModule do
  describe '.find_by_subdomain' do
    it 'finds the maintenance module' do
      host_module = described_class.find_by_subdomain('manutencao')

      expect(host_module.key).to eq(:maintenance)
      expect(host_module.resources).to eq(Ability::MAINTENANCE_RESOURCES)
      expect(host_module.feature).to eq(:maintenance)
    end

    it 'finds the HR module' do
      host_module = described_class.find_by_subdomain('rh')

      expect(host_module.key).to eq(:hr)
      expect(host_module.resources).to eq(%i[hr hr_pendencies employees job_positions work_schedules vacations risk_assessments life_insurances emergency_contacts
                                             time_cards disciplinary_actions])
      expect(host_module.feature).to eq(:hr)
    end

    it 'finds the app with every resource behind the full access' do
      host_module = described_class.find_by_subdomain('app')

      expect(host_module.key).to eq(:app)
      expect(host_module.allowed_resources).to be_nil
      expect(host_module.access).to eq(:app)
      expect(host_module).to be_access_required
    end

    it 'finds the logistics module open to every signed in user' do
      host_module = described_class.find_by_subdomain('logistica')

      expect(host_module.key).to eq(:logistics)
      expect(host_module.feature).to be_nil
      expect(host_module).not_to be_access_required
    end

    it 'finds the docs module open to every signed in user without screens of other modules' do
      host_module = described_class.find_by_subdomain('docs')

      expect(host_module.key).to eq(:docs)
      expect(host_module.allowed_resources).to eq([])
      expect(host_module.feature).to be_nil
      expect(host_module).not_to be_access_required
    end

    it 'returns nil for an unknown subdomain' do
      expect(described_class.find_by_subdomain('www')).to be_nil
    end
  end

  describe '.access_slugs' do
    it 'lists the access resources of the modules that require one' do
      expect(described_class.access_slugs).to eq(%i[app maintenance hr])
    end
  end

  describe '#allowed_resources' do
    before do
      %w[manifests maintenance_orders vehicles employees app].each { |slug| create(:resource, slug:) }
    end

    it 'lists the logistics resources out of the maintenance module and HR' do
      expect(described_class.find_by_subdomain('logistica').allowed_resources).to contain_exactly(:manifests, :vehicles)
    end

    context 'when a resource is registered after the modules were loaded' do
      let!(:host_module) { described_class.find_by_subdomain('logistica') }
      let!(:customers) { create(:resource, slug: 'customers') }

      it 'includes the new resource in the logistics resources' do
        expect(host_module.allowed_resources).to contain_exactly(:manifests, :vehicles, customers.slug.to_sym)
      end
    end

    it 'keeps the fixed resources of the maintenance module' do
      expect(described_class.find_by_subdomain('manutencao').allowed_resources).to eq(Ability::MAINTENANCE_RESOURCES)
    end
  end

  describe '#enabled?' do
    let(:tenant) { create(:tenant) }
    let(:host_module) { described_class.find_by_subdomain('rh') }

    it 'is always enabled for a module without a flag' do
      expect(described_class.find_by_subdomain('logistica').enabled?(tenant)).to be(true)
      expect(described_class.find_by_subdomain('app').enabled?(tenant)).to be(true)
    end

    it 'is disabled when the flag is off for the tenant' do
      expect(host_module.enabled?(tenant)).to be(false)
    end

    it 'is enabled when the flag is on for the tenant' do
      Flipper.enable_actor(:hr, tenant)

      expect(host_module.enabled?(tenant)).to be(true)
    end
  end

  describe '#host' do
    it 'joins the subdomain with the domain of the application' do
      expect(described_class.find_by_subdomain('manutencao').host).to eq(Rails.application.config.x.maintenance_host)
    end
  end

  describe '#return_target?' do
    it 'accepts every module but the documentation' do
      expect(described_class.all.select(&:return_target?).map(&:key)).to eq(%i[app logistics maintenance hr])
    end
  end
end
