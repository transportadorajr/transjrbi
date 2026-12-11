require 'rails_helper'

RSpec.describe Entity do
  let(:address_class) do
    Class.new(described_class) do
      attribute :city, field: 'cidade', type: :string
    end
  end

  let(:person_class) do
    address = address_class

    Class.new(described_class) do
      attribute :id, field: 'identificador', type: :integer
      attribute :name, field: 'nomeCompleto', type: :string
      attribute :born_on, field: 'dtNascimento', type: :date
      attribute :hired_on, field: 'admissao', type: :date, of: '%d/%m/%Y'
      attribute :seen_at, field: 'visto', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
      attribute :salary, field: 'salario', type: :decimal
      attribute :latitude, field: 'lat', type: :float
      attribute :driver, field: 'motorista', type: :boolean
      attribute :gender, field: 'genero', type: :enum, of: { male: 1, female: 2 }
      attribute :tags, field: 'tags', type: :array, of: :string
      attribute :address, field: 'endereco', type: address
      attribute :previous_addresses, field: 'enderecos', type: :array, of: address
      attribute :zip_code, field: %w[contato cep], type: :string
    end
  end

  let(:payload) do
    {
      'identificador' => '1', 'nomeCompleto' => 'John Doe', 'dtNascimento' => '1990-01-01', 'admissao' => '02/03/2020',
      'visto' => '2026-01-01 08:30:00', 'salario' => '1234.56', 'lat' => '-25.2049232', 'motorista' => 1, 'genero' => 1,
      'tags' => %w[a b], 'endereco' => { 'cidade' => 'Cascavel' }, 'enderecos' => [{ 'cidade' => 'Toledo' }], 'contato' => { 'cep' => '85800-000' }
    }
  end

  describe 'reading a payload' do
    it 'casts every field to its type under the attribute name' do
      person = person_class.new(payload)

      expect(person).to have_attributes(
        id: 1, name: 'John Doe', born_on: Date.new(1990, 1, 1), hired_on: Date.new(2020, 3, 2),
        seen_at: Time.zone.local(2026, 1, 1, 8, 30), salary: BigDecimal('1234.56'), latitude: -25.2049232, driver: true,
        gender: :male, tags: %w[a b], zip_code: '85800-000'
      )
      expect(person).to be_driver
      expect(person).to be_male
      expect(person).not_to be_female
      expect(person.address).to be_a(address_class).and have_attributes(city: 'Cascavel')
      expect(person.previous_addresses.map(&:city)).to eq(['Toledo'])
      expect(person.raw_gender).to eq(1)
    end

    it 'returns nil for the fields the payload does not have' do
      person = person_class.new({})

      expect(person).to have_attributes(id: nil, born_on: nil, gender: nil, address: nil, tags: nil, zip_code: nil)
    end

    it 'returns nil for an enum value it does not know' do
      expect(person_class.new({ 'genero' => 9 }).gender).to be_nil
    end

    it 'lists the attributes and the enum values' do
      person = person_class.new(payload)

      expect(person.attributes).to include(id: 1, name: 'John Doe', gender: :male)
      expect(person_class.genders).to eq(male: 1, female: 2)
    end

    it 'refuses something that is not a hash' do
      expect { person_class.new([1]) }.to raise_error(ArgumentError, 'expected a Hash or an Entity, got Array')
    end
  end

  describe 'writing a payload' do
    it 'stores each attribute under the field of the API, converted back to the type the API expects' do
      person = person_class.new(
        id: 2, name: 'Mary Smith', born_on: Date.new(1990, 1, 2), hired_on: Date.new(2021, 4, 5),
        seen_at: Time.zone.local(2026, 6, 2, 0, 2, 1), gender: :female, address: address_class.new(city: 'Maringá'), zip_code: '87000-000'
      )

      expect(described_class.serialize(person)).to eq(
        'identificador' => 2, 'nomeCompleto' => 'Mary Smith', 'dtNascimento' => '1990-01-02', 'admissao' => '05/04/2021',
        'visto' => '2026-06-02 00:02:01', 'genero' => 2, 'endereco' => { 'cidade' => 'Maringá' }, 'contato' => { 'cep' => '87000-000' }
      )
    end

    it 'accepts the value of the API for an enum' do
      expect(described_class.serialize(person_class.new(gender: 2))).to eq('genero' => 2)
    end

    it 'raises an argument error for an enum value it does not know' do
      expect { person_class.new(gender: :other) }.to raise_error(ArgumentError, 'invalid value: :other (expected one of male, female)')
    end
  end

  describe '.wrap_many' do
    it 'wraps every hash of a list and treats nil as an empty list' do
      people = person_class.wrap_many([payload, { 'identificador' => 2 }])

      expect(people.map(&:id)).to eq([1, 2])
      expect(person_class.wrap_many(nil)).to eq([])
    end
  end

  describe '.cast' do
    it 'keeps an entity of the class and returns nil for nil' do
      person = person_class.new(payload)

      expect(person_class.cast(person)).to be(person)
      expect(person_class.cast(nil)).to be_nil
    end
  end

  describe 'equality' do
    it 'compares the class and the payload' do
      expect(person_class.new(payload)).to eq(person_class.new(payload.dup))
      expect(person_class.new(payload)).not_to eq(payload)
      expect(person_class.new(payload)).not_to eq(address_class.new(payload))
    end
  end

  describe 'inheritance' do
    it 'keeps the attributes of the parent class' do
      employee_class = Class.new(person_class) { attribute :role, field: 'cargo', type: :string }

      expect(employee_class.new(payload.merge('cargo' => 'Motorista'))).to have_attributes(name: 'John Doe', role: 'Motorista')
      expect(person_class.attribute_names).not_to include(:role)
    end
  end

  describe '#inspect' do
    it 'shows the attributes by their names' do
      expect(address_class.new({ 'cidade' => 'Cascavel' }).inspect).to end_with('city: "Cascavel">')
    end
  end
end
