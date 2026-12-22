module Evolution
  class Media < Entity
    attribute :content_type, field: 'mimetype', type: :string
    attribute :base64, type: :string

    def inspect
      "#<#{self.class.name} content_type=#{content_type.inspect} base64=[FILTERED]>"
    end
  end
end
