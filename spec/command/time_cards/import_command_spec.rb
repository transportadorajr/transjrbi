require 'rails_helper'

RSpec.describe TimeCards::ImportCommand do
  let!(:tenant) { create(:tenant) }
  let!(:employee) { create(:employee, tenant:, name: 'JOÃO DA SILVA', legal_id: '52998224725', registration: '8') }
  let(:days) do
    [
      ['03/11/2026 - Ter', '08:15', '12:10', '13:27', '21:07', '08:00', nil, '03:35'],
      ['09/11/2026 - Seg', 'FALTA', 'FALTA', nil, nil, nil, '08:00'],
      ['16/11/2026 - Seg', '08:20', '12:04', '13:30*', '19:08', '08:00', nil, '01:22'],
    ]
  end
  let(:totals) { ['16:00', '08:00', '04:57', '00:00', '00:00'] }

  describe '.call' do
    it 'saves the time card and its days for the employee found by the CPF' do
      path = secullum_time_card_file(name: 'JOAO DA SILVA', legal_id: '529.982.247-25', days:, totals:)

      result = nil
      expect { result = described_class.call(tenant, path, '.xlsx') }
        .to change(TimeCard, :count).by(1).and change(TimeCardDay, :count).by(3)

      expect(result).to have_attributes(imported: [employee], errors: [])
      time_card = TimeCard.last
      expect(time_card).to have_attributes(
        tenant:, employee:, start_on: Date.new(2026, 11, 1), end_on: Date.new(2026, 11, 30), normal_minutes: 960,
        absence_minutes: 480, overtime_50_minutes: 297, overtime_100_minutes: 0, night_minutes: 0
      )
      expect(time_card.days.map { |day| [day.date, day.status_type, day.punches, day.manual_punches, day.overtime_50_minutes] }).to eq(
        [
          [Date.new(2026, 11, 3), 'worked', %w[08:15 12:10 13:27 21:07], [], 215],
          [Date.new(2026, 11, 9), 'absence', [], [], 0],
          [Date.new(2026, 11, 16), 'worked', %w[08:20 12:04 13:30 19:08], %w[13:30], 82],
        ],
      )
      expect(time_card.days.map(&:tenant).uniq).to eq([tenant])
      expect(time_card.days.map(&:employee).uniq).to eq([employee])
    end

    it 'finds the employee by the registration and the name when the time card has no CPF' do
      path = secullum_time_card_file(name: 'JOAO DA SILVA', registration: '8', days:, totals:)

      result = described_class.call(tenant, path, '.xlsx')

      expect(result).to have_attributes(imported: [employee], errors: [])
      expect(TimeCard.last.employee).to eq(employee)
    end

    it 'replaces the time card already imported for the same period' do
      path = secullum_time_card_file(name: 'JOAO DA SILVA', legal_id: '52998224725', days:, totals:)
      described_class.call(tenant, path, '.xlsx')
      corrected = secullum_time_card_file(name: 'JOAO DA SILVA', legal_id: '52998224725', days: days.first(1),
                                          totals: ['08:00', '00:00', '03:35', '00:00', '00:00'])

      expect { described_class.call(tenant, corrected, '.xlsx') }
        .to change(TimeCardDay, :count).by(-2).and not_change(TimeCard, :count)

      expect(employee.time_cards.sole).to have_attributes(normal_minutes: 480, absence_minutes: 0, overtime_50_minutes: 215)
      expect(employee.time_cards.sole.days.map(&:date)).to eq([Date.new(2026, 11, 3)])
    end

    it 'reports the time card of an employee that is not registered' do
      other_tenant = create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra')
      create(:employee, tenant: other_tenant, name: 'MARIA SOUZA', legal_id: '11144477735')
      path = secullum_time_card_file({ name: 'MARIA SOUZA', legal_id: '111.444.777-35', days:, totals: },
                                     { name: 'JOAO DA SILVA', legal_id: '52998224725', days:, totals: })

      result = nil
      expect { result = described_class.call(tenant, path, '.xlsx') }.to change(TimeCard, :count).by(1)

      expect(result).to have_attributes(imported: [employee],
                                        errors: ['Nenhum funcionário cadastrado com o CPF ou a matrícula de MARIA SOUZA.'])
    end

    it 'reports a file without a time card' do
      path = xlsx_file([%w[Cliente Origem], %w[17469701006612 IPATINGA]])

      result = described_class.call(tenant, path, '.xlsx')

      expect(result).to have_attributes(imported: [], errors: ['Nenhum cartão ponto do Secullum foi encontrado no arquivo.'])
    end

    it 'reports a file that cannot be read' do
      result = described_class.call(tenant, Rails.root.join('Gemfile'), '.xlsx')

      expect(result.imported).to eq([])
      expect(result.errors.sole).to start_with('Não foi possível ler o arquivo:')
    end
  end
end
