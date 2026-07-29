# frozen_string_literal: true

module Assimp
  class TextureCopier
    def copy(pointer)
      source = Native::Texture.new(pointer)
      byte_size = source[:height].zero? ? source[:width] : source[:width] * source[:height] * 4
      EmbeddedTexture.new(
        width: source[:width],
        height: source[:height],
        format_hint: source[:format_hint].to_ptr.read_string(9).delete("\0"),
        filename: source[:filename].to_s,
        bytes: NativeReader.bytes(source[:data], byte_size)
      )
    end
  end
end
