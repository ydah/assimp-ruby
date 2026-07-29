# frozen_string_literal: true

module Assimp
  class EmbeddedTexture
    attr_reader :width, :height, :format_hint, :filename, :bytes

    def initialize(width:, height:, format_hint:, filename:, bytes:)
      @width = Integer(width)
      @height = Integer(height)
      @format_hint = String(format_hint).dup.freeze
      @filename = String(filename).dup.freeze
      @bytes = String(bytes).dup.force_encoding(Encoding::BINARY).freeze
      expected = compressed? ? @width : @width * @height * 4
      raise ArgumentError, "texture has #{@bytes.bytesize} bytes, expected #{expected}" unless @bytes.bytesize == expected

      freeze
    end

    def compressed?
      height.zero?
    end
  end
end
