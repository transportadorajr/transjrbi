class GerensatRequestForm < BaseForm
  DATE_FORMAT = /\A\d{4}-\d{2}-\d{2}\z/
  INTEGER_FORMAT = /\A\d+\z/

  attr_reader :endpoint, :values

  validate :parameters_must_be_valid
  validate :period_must_be_ordered

  def initialize(endpoint:, values: {})
    super()
    @endpoint = endpoint
    @values = values.to_h.stringify_keys
  end

  def arguments
    endpoint.parameters.to_h { |parameter| [parameter.name.to_sym, cast(parameter)] }
  end

  private

  def parameters_must_be_valid
    endpoint.parameters.each { |parameter| validate_parameter(parameter) }
  end

  def validate_parameter(parameter)
    value = raw_value(parameter)
    return if parameter.type == :boolean
    return errors.add(:base, :parameter_blank, parameter: parameter.name) if value.blank? && parameter.required?
    return if value.blank?

    errors.add(:base, :"parameter_#{parameter.type}", parameter: parameter.name) unless valid_format?(parameter, value)
  end

  def valid_format?(parameter, value)
    case parameter.type
    when :integer then value.match?(INTEGER_FORMAT)
    when :date then value.match?(DATE_FORMAT) && Date.valid_date?(*value.split('-').map(&:to_i))
    else true
    end
  end

  def period_must_be_ordered
    from = date_argument('di')
    to = date_argument('df')
    return if from.nil? || to.nil? || from <= to

    errors.add(:base, :period_order)
  end

  def date_argument(name)
    parameter = endpoint.parameters.find { |candidate| candidate.name == name && candidate.type == :date }
    return if parameter.nil? || !valid_format?(parameter, raw_value(parameter))

    cast(parameter)
  end

  def raw_value(parameter)
    values[parameter.name].to_s.strip
  end

  def cast(parameter)
    value = raw_value(parameter)

    case parameter.type
    when :boolean then ActiveModel::Type::Boolean.new.cast(value) || false
    when :integer then value.presence && Integer(value, 10)
    when :date then value.presence && Date.iso8601(value)
    else value.presence
    end
  end
end
