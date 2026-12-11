class Entity < SimpleDelegator
  module Types
    class << self
      def find(type, **config)
        return type if type.is_a?(Class)

        {
          nil => -> { ActiveModel::Type::Value.new },
          array: -> { Types::Array.new(**config) },
          boolean: -> { ActiveModel::Type::Boolean.new },
          string: -> { ActiveModel::Type::String.new },
          integer: -> { ActiveModel::Type::Integer.new },
          decimal: -> { ActiveModel::Type::Decimal.new },
          float: -> { ActiveModel::Type::Float.new },
          date: -> { Types::Date.new(**config) },
          datetime: -> { Types::DateTime.new(**config) },
          enum: -> { Types::Enum.new(**config) },
        }.fetch(type).call
      end

      def dump(serializer, value)
        serializer.is_a?(Enum) ? serializer.serialize(value) : serializer.serialize(serializer.cast(value))
      end
    end

    class Array < ActiveModel::Type::Value
      attr_reader :of

      def initialize(of: nil)
        super()
        @of = of
      end

      def serialize(value)
        value&.map { |item| Types.find(of).serialize(item) }
      end

      private

      def cast_value(value)
        ::Array.wrap(value).map { |item| Types.find(of).cast(item) }.freeze
      end
    end

    class Enum < ActiveModel::Type::Value
      attr_reader :config

      def initialize(of:)
        super()
        @config = of.stringify_keys
      end

      def serialize(value)
        return if value.nil?
        return value if config.value?(value)

        config.fetch(value.to_s) { raise ArgumentError, "invalid value: #{value.inspect} (expected one of #{config.keys.join(', ')})" }
      end

      private

      def cast_value(value)
        return value.to_sym if config.key?(value.to_s)

        config.key(value)&.to_sym
      end
    end

    class Date < ActiveModel::Type::Date
      attr_reader :format

      def initialize(of: nil)
        super()
        @format = of
      end

      def serialize(value)
        return value&.iso8601 if format.nil? || value.nil?

        value.strftime(format)
      end

      private

      def cast_value(value)
        return super unless format && value.is_a?(String)

        ::Date.strptime(value, format)
      end
    end

    class DateTime < ActiveModel::Type::Value
      attr_reader :format

      def initialize(of: nil)
        super()
        @format = of
      end

      def serialize(value)
        return value&.iso8601 if format.nil? || value.nil?

        value.strftime(format)
      end

      private

      def cast_value(value)
        return value.in_time_zone if value.respond_to?(:in_time_zone) && !value.is_a?(String)
        return if value.blank?

        format ? ::Time.zone.strptime(value, format) : ::Time.zone.parse(value)
      end
    end
  end

  class << self
    def attribute(name, field: name.to_s, type: nil, **config)
      attribute_names << name
      attribute_definitions[name] = { field:, type: }

      path = Array(field)
      serializer = Types.find(type, **config)

      define_method(:"raw_#{name}") { dig(*path) }
      define_method(name) { serializer.cast(public_send(:"raw_#{name}")) }
      define_method(:"#{name}=") { |value| write_raw(path, Types.dump(serializer, value)) }
      define_method(:"#{name}?") { public_send(name) } if serializer.is_a?(ActiveModel::Type::Boolean)

      define_enum(name, serializer) if type == :enum
    end

    def attribute_names
      @attribute_names ||= []
    end

    def attribute_definitions
      @attribute_definitions ||= {}
    end

    def wrap_many(values)
      Array.wrap(values).map { |value| cast(value) }
    end

    def cast(raw)
      return raw if raw.nil? || raw.is_a?(self)

      new(raw)
    end

    def serialize(entity)
      entity.is_a?(Entity) ? entity.__getobj__ : entity
    end

    def inherited(subclass)
      super

      subclass.attribute_names.concat(attribute_names)
      subclass.attribute_definitions.merge!(attribute_definitions)
    end

    private

    def define_enum(name, serializer)
      define_singleton_method(name.to_s.pluralize) { serializer.config.symbolize_keys }

      serializer.config.each_key do |key|
        define_method(:"#{key}?") { public_send(name) == key.to_sym }
      end
    end
  end

  def initialize(hash = {}, **attributes)
    raise ArgumentError, "expected a Hash or an Entity, got #{hash.class}" unless hash.is_a?(Hash) || hash.is_a?(Entity)

    super(hash.is_a?(Entity) ? hash.__getobj__ : hash)
    assign_attributes(attributes)
  end

  def attributes
    self.class.attribute_names.index_with { |name| public_send(name) }
  end

  def assign_attributes(attributes)
    attributes.each { |name, value| public_send(:"#{name}=", value) }

    self
  end

  def ==(other)
    other.instance_of?(self.class) && other.__getobj__ == __getobj__
  end
  alias eql? ==

  def hash
    [self.class, __getobj__].hash
  end

  def inspect
    "#<#{self.class.name} #{attributes.map { |name, value| "#{name}: #{value.inspect}" }.join(', ')}>"
  end

  private

  def write_raw(path, value)
    target = path[0..-2].reduce(__getobj__) { |hash, key| hash[key] ||= {} }
    target[path.last] = value
  end
end
