require 'rails_helper'

RSpec.describe Atua::Report do
  describe '#periods' do
    it 'returns a single empty period for a report without period' do
      expect(described_class.find(:customers).periods(nil, nil)).to eq([[nil, nil]])
    end

    it 'refuses dates on a report without period' do
      expect { described_class.find(:vehicles).periods(Date.new(2026, 10, 1), nil) }
        .to raise_error(ArgumentError, 'O relatório vehicles não aceita período.')
    end

    it 'keeps a period shorter than 31 days in a single slice' do
      expect(described_class.find(:manifests).periods(Date.new(2026, 10, 1), Date.new(2026, 10, 13)))
        .to eq([[Date.new(2026, 10, 1), Date.new(2026, 10, 13)]])
    end

    it 'splits a longer period in monthly slices' do
      expect(described_class.find(:expenses).periods(Date.new(2026, 9, 15), Date.new(2026, 11, 2))).to eq(
        [
          [Date.new(2026, 9, 15), Date.new(2026, 9, 30)],
          [Date.new(2026, 10, 1), Date.new(2026, 10, 31)],
          [Date.new(2026, 11, 1), Date.new(2026, 11, 2)],
        ],
      )
    end

    it 'defaults the period to the current day' do
      travel_to Time.zone.local(2026, 10, 14, 9) do
        expect(described_class.find(:transport_documents).periods(nil, nil)).to eq([[Date.new(2026, 10, 14), Date.new(2026, 10, 14)]])
      end
    end

    it 'refuses a start date after the end date' do
      expect { described_class.find(:manifests).periods(Date.new(2026, 10, 2), Date.new(2026, 10, 1)) }
        .to raise_error(ArgumentError, 'A data inicial é posterior à data final.')
    end
  end

  describe '#scheduled_period' do
    it 'keeps a business day of expenses' do
      expect(described_class.find(:expenses).scheduled_period(Date.new(2026, 10, 14), Date.new(2026, 10, 14)))
        .to eq([Date.new(2026, 10, 14), Date.new(2026, 10, 14)])
    end

    it 'does not import the expenses on the weekend' do
      report = described_class.find(:expenses)

      expect(report.scheduled_period(Date.new(2026, 10, 10), Date.new(2026, 10, 10))).to be_nil
      expect(report.scheduled_period(Date.new(2026, 10, 11), Date.new(2026, 10, 11))).to be_nil
      expect(report.scheduled_period(Date.new(2026, 10, 10), Date.new(2026, 10, 11))).to be_nil
    end

    it 'imports the expenses of the weekend before on a Monday' do
      expect(described_class.find(:expenses).scheduled_period(Date.new(2026, 10, 12), Date.new(2026, 10, 12)))
        .to eq([Date.new(2026, 10, 10), Date.new(2026, 10, 12)])
    end

    it 'keeps a longer period of expenses that starts on a Monday' do
      expect(described_class.find(:expenses).scheduled_period(Date.new(2026, 6, 1), Date.new(2026, 6, 30)))
        .to eq([Date.new(2026, 6, 1), Date.new(2026, 6, 30)])
    end

    it 'keeps a period of expenses that reaches a business day' do
      expect(described_class.find(:expenses).scheduled_period(Date.new(2026, 10, 11), Date.new(2026, 10, 13)))
        .to eq([Date.new(2026, 10, 11), Date.new(2026, 10, 13)])
    end

    it 'keeps the weekend of a report imported on every day' do
      expect(described_class.find(:transport_documents).scheduled_period(Date.new(2026, 10, 10), Date.new(2026, 10, 10)))
        .to eq([Date.new(2026, 10, 10), Date.new(2026, 10, 10)])
    end

    it 'keeps a report without period' do
      expect(described_class.find(:customers).scheduled_period(nil, nil)).to eq([nil, nil])
    end
  end
end
