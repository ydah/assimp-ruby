# frozen_string_literal: true

module Assimp
  module NativeReader
    module_function

    def pointers(pointer, count)
      return [] if count.zero?
      raise ImportError, "native pointer array is null" if pointer.null?

      pointer.read_array_of_pointer(count)
    end

    def struct_at(pointer, type, index)
      type.new(pointer + (type.size * index))
    end

    def bytes(pointer, size)
      return "".b.freeze if size.zero?
      raise ImportError, "native data pointer is null" if pointer.null?

      pointer.read_bytes(size).force_encoding(Encoding::BINARY).freeze
    end
  end
end
