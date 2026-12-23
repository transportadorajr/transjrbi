require 'rails_helper'

RSpec.describe Menu do
  let!(:tenant) { create(:tenant) }

  before { Current.tenant = tenant }

  context 'without a feature flag' do
    it 'is shown' do
      expect(described_class.new(name: :freight_billing, url: '/freight_billing')).to be_show
    end
  end

  context 'with a feature flag turned off' do
    it 'is hidden' do
      expect(described_class.new(name: :trips, url: '/trips', feature: 'trips_dashboard')).not_to be_show
    end

    it 'hides a group whose only item is behind the flag' do
      menu = described_class.new(name: :intelligence, menus: [{ name: :trips, url: '/trips', feature: 'trips_dashboard' }])

      expect(menu).not_to be_show
    end
  end

  context 'with a feature flag turned on for the tenant', flipper: { trips_dashboard: :tenant } do
    it 'is shown' do
      expect(described_class.new(name: :trips, url: '/trips', feature: 'trips_dashboard')).to be_show
    end

    it 'is hidden for another tenant' do
      Current.tenant = create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra')

      expect(described_class.new(name: :trips, url: '/trips', feature: 'trips_dashboard')).not_to be_show
    end
  end

  context 'with a resource' do
    let!(:freight_billing) { create(:resource, slug: 'freight_billing') }
    let!(:customers) { create(:resource, slug: 'customers') }
    let(:operator) { create(:user, tenant:, user_type: :operator) }
    let(:ability) { Ability.new(operator) }

    before { create(:access, user: operator, resource: freight_billing, reads: true) }

    it 'is shown when the user can read the resource' do
      expect(described_class.new(name: :freight_billing, resource: 'freight_billing')).to be_show(ability)
    end

    it 'is hidden when the user cannot read the resource' do
      expect(described_class.new(name: :customers, resource: 'customers')).not_to be_show(ability)
    end

    it 'is hidden without an ability' do
      expect(described_class.new(name: :freight_billing, resource: 'freight_billing')).not_to be_show
    end

    it 'hides a group whose items the user cannot read' do
      menu = described_class.new(name: :registrations, menus: [{ name: :customers, resource: 'customers' }])

      expect(menu).not_to be_show(ability)
    end

    it 'shows a group when the user can read one of its items' do
      menu = described_class.new(
        name: :intelligence,
        menus: [{ name: :freight_billing, resource: 'freight_billing' }, { name: :customers, resource: 'customers' }],
      )

      expect(menu).to be_show(ability)
    end

    it 'checks the action against a model' do
      menu = described_class.new(name: :users, resource: 'User', action: 'create')

      expect(menu).not_to be_show(ability)
      expect(menu).to be_show(Ability.new(create(:user, tenant:, user_type: :admin)))
    end

    it 'lands on the menu itself when it has no items' do
      menu = described_class.new(name: :freight_billing, resource: 'freight_billing', url: '/freight_billing')

      expect(menu.landing(ability).url).to eq('/freight_billing')
    end

    it 'lands on the first item of a group the user can read' do
      menu = described_class.new(
        name: :intelligence,
        menus: [
          { name: :customers, resource: 'customers', url: '/customers' },
          { name: :freight_billing, resource: 'freight_billing', url: '/freight_billing' },
        ],
      )

      expect(menu.landing(ability).url).to eq('/freight_billing')
    end

    it 'has no landing when the user cannot read the menu' do
      menu = described_class.new(name: :registrations, menus: [{ name: :customers, resource: 'customers' }])

      expect(menu.landing(ability)).to be_nil
    end
  end

  describe '.sidebar' do
    it 'uses the menu of the module' do
      expect(described_class.sidebar(:maintenance).pluck(:name)).to eq(described_class.find_and_wrap(:maintenance).pluck(:name))
    end

    it 'adds the maintenance and HR groups after the logistics menu on the app' do
      menus = described_class.sidebar(:app)
      logistics = described_class.find_and_wrap(:logistics)

      expect(menus.first(logistics.size).pluck(:name)).to eq(logistics.pluck(:name))
      expect(menus[logistics.size, 2].map(&:name)).to eq(%w[Manutenção RH])
      expect(menus[logistics.size, 2].map(&:feature)).to eq(%i[maintenance hr])
    end

    it 'ends the app menu with the integrations group' do
      integrations = described_class.sidebar(:app).last

      expect(integrations.name).to eq('Integrações')
      expect(integrations.menus.map { |menu| [menu.name, menu.url, menu.resource] })
        .to eq([['Atua', '/integrations/atua_account/edit', 'integrations'],
                ['WhatsApp', '/integrations/whatsapp_account/edit', 'integrations'],
                ['TomTom', '/integrations/tomtom_account/edit', 'integrations'],
                ['Cloudflare R2', '/integrations/r2_account/edit', 'integrations'],
                ['OpenAI', '/integrations/open_ai_account/edit', 'integrations'],
                ['Evolution API', '/integrations/evolution_account/edit', 'integrations'],
                ['Gerensat (API)', '/gerensat_docs', 'gerensat_docs']])
    end

    it 'adds the Copiloto group to the app menu only' do
      copilot = described_class.sidebar(:app)[-2]

      expect(copilot.name).to eq('Copiloto JR')
      expect(copilot.menus.map { |menu| [menu.name, menu.url, menu.resource] }).to eq(
        [['Conexão', '/copilot/connection', 'copilot_connection'], ['Contatos', '/copilot/contacts', 'copilot_contacts'],
         ['Perguntas frequentes', '/copilot/faqs', 'copilot_faqs'], ['Métricas', '/copilot/metrics', 'copilot_metrics']],
      )
      %i[logistics maintenance hr].each do |namespace|
        expect(described_class.sidebar(namespace).map(&:name)).not_to include('Copiloto JR')
      end
    end

    it 'leaves the integrations group out of the other hosts' do
      %i[logistics maintenance hr].each do |namespace|
        expect(described_class.sidebar(namespace).map(&:name)).not_to include('Integrações')
      end
    end

    it 'flattens the HR groups and leaves out the items the logistics menu already has' do
      maintenance, hr = described_class.sidebar(:app).last(4).first(2)

      expect(maintenance.menus.pluck(:url)).to eq(%w[/maintenance_orders /workshop_employees /suppliers /maintenance_parts /maintenance_services
                                                     /component_change_alerts/oil /component_change_alerts/battery
                                                     /component_change_alerts/arla_filter /vehicle_component_changes])
      expect(hr.menus.pluck(:url)).to include('/employees', '/vacations', '/life_insurances')
      expect(hr.menus).to all(satisfy { |menu| menu.menus.empty? })
    end
  end
end
