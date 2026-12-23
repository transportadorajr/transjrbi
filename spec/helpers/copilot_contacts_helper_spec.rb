require 'rails_helper'

RSpec.describe CopilotContactsHelper do
  let!(:tenant) { create(:tenant) }

  describe '#copilot_contacts_menu' do
    let!(:contact) { create(:copilot_contact, tenant:) }

    it 'offers the actions only to who can update' do
      helper.define_singleton_method(:can?) { |*| true }

      expect(helper.copilot_contacts_menu(contact).pluck(:name)).to eq(%i[edit deactivate])

      contact.update!(activated: false)

      expect(helper.copilot_contacts_menu(contact).pluck(:name)).to eq(%i[edit activate])

      helper.define_singleton_method(:can?) { |*| false }

      expect(helper.copilot_contacts_menu(contact)).to be_empty
    end
  end

  describe '#copilot_contact_driver_name' do
    let!(:driver) { create(:driver, tenant:, code: 77, display_name: 'TONHO') }
    let!(:contact) { create(:copilot_contact, tenant:, driver:) }

    it 'prefers the name of Atua, then the display name and the code' do
      expect(helper.copilot_contact_driver_name(contact, { 77 => 'ANTONIO RAMOS' })).to eq('ANTONIO RAMOS')
      expect(helper.copilot_contact_driver_name(contact, {})).to eq('TONHO (77)')

      driver.update!(display_name: nil)

      expect(helper.copilot_contact_driver_name(contact.reload, {})).to eq('Código 77')
      expect(helper.copilot_contact_driver_name(build(:copilot_contact), {})).to eq(I18n.t('tax.blank'))
    end
  end

  describe '#copilot_contact_default_plate' do
    it 'shows the plate or a blank mark' do
      expect(helper.copilot_contact_default_plate(build(:copilot_contact, default_plate: 'abc-1d23'))).to eq('ABC1D23')
      expect(helper.copilot_contact_default_plate(build(:copilot_contact))).to eq(I18n.t('tax.blank'))
    end
  end

  describe '#copilot_contact_driver_options' do
    let!(:driver) { create(:driver, tenant:, code: 77, display_name: nil) }
    let!(:contact) { create(:copilot_contact, tenant:, driver:) }

    before { create(:atua_vehicle, tenant:, driver_code: 80, driver_name: 'BRUNO DIAS') }

    it 'lists the drivers of Atua and keeps the current one' do
      form = Copilot::ContactForm.for_contact(contact)

      expect(helper.copilot_contact_driver_options(form)).to eq([['Código 77', 77], ['BRUNO DIAS (80)', 80]])
    end

    context 'when the current driver is in Atua' do
      before { create(:atua_vehicle, tenant:, driver_code: 77, driver_name: 'ANTONIO RAMOS') }

      it 'does not repeat it' do
        form = Copilot::ContactForm.for_contact(contact)

        expect(helper.copilot_contact_driver_options(form)).to eq([['ANTONIO RAMOS (77)', 77], ['BRUNO DIAS (80)', 80]])
      end
    end
  end
end
