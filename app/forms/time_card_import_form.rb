class TimeCardImportForm < BaseForm
  EXTENSIONS = %w[.xlsx .xls].freeze

  attribute :files, default: -> { [] }

  validate :files_must_be_present
  validate :files_must_be_spreadsheets

  attr_accessor :tenant
  attr_reader :result

  def submit
    results = uploads.map { |file| TimeCards::ImportCommand.call(tenant, file.path, extension(file)) }
    @result = TimeCards::ImportCommand::Result.new(imported: results.flat_map(&:imported).uniq, errors: results.flat_map(&:errors))
  end

  private

  def uploads
    Array(files).compact_blank
  end

  def extension(file)
    File.extname(file.original_filename.to_s).downcase
  end

  def files_must_be_present
    errors.add(:files, :blank) if uploads.empty?
  end

  def files_must_be_spreadsheets
    return if uploads.all? { |file| file.respond_to?(:original_filename) && EXTENSIONS.include?(extension(file)) }

    errors.add(:files, :invalid_extension, extensions: EXTENSIONS.join(', '))
  end
end
