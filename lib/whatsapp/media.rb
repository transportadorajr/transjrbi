module Whatsapp
  class Media < Entity
    attribute :content_type, field: 'contentType', type: :string
    attribute :base64, type: :string

    def mime_type
      content_type.to_s.split(';').first.to_s.strip.downcase
    end

    def content
      base64.to_s.unpack1('m')
    end

    def size
      base64.to_s.delete("=\n").bytesize * 3 / 4
    end

    def data_url
      "data:#{mime_type};base64,#{base64}"
    end

    def inspect
      "#<#{self.class.name} content_type=#{content_type.inspect} base64=[FILTERED]>"
    end
  end
end
