module OpenAi
  class Tool < Entity
    TYPE = 'function'.freeze

    attribute :type, type: :string
    attribute :name, type: :string
    attribute :description, type: :string
    attribute :parameters
    attribute :strict, type: :boolean

    class << self
      def build(name:, description:, parameters:, strict: true)
        new(type: TYPE, name:, description:, parameters:, strict:)
      end
    end
  end
end
