# frozen_string_literal: true

require_relative "generated"

module Assimp
  module Native
    class StringValue
      AI_MAXLEN = 1024

      def to_s
        size = [self[:length], AI_MAXLEN - 1].min
        self[:data].to_ptr.read_string_length(size).force_encoding(Encoding::UTF_8)
      end
    end

    class Vector3D
      def to_a
        [self[:x], self[:y], self[:z]]
      end
    end

    class Quaternion
      def to_a
        [self[:x], self[:y], self[:z], self[:w]]
      end
    end

    class Color4D
      def to_a
        [self[:r], self[:g], self[:b], self[:a]]
      end
    end

    class Matrix4x4
      FIELDS = %i[a1 a2 a3 a4 b1 b2 b3 b4 c1 c2 c3 c4 d1 d2 d3 d4].freeze
      COLUMN_MAJOR_FIELDS = %i[a1 b1 c1 d1 a2 b2 c2 d2 a3 b3 c3 d3 a4 b4 c4 d4].freeze

      def to_column_major
        COLUMN_MAJOR_FIELDS.map { |field| self[field] }
      end
    end

    class LegacyBone < FFI::Struct
      layout :name, StringValue.by_value,
             :num_weights, :uint,
             :weights, :pointer,
             :offset_matrix, Matrix4x4.by_value
    end

    class LegacyVectorKey < FFI::Struct
      layout :time, :double,
             :value, Vector3D.by_value
    end

    class LegacyQuatKey < FFI::Struct
      layout :time, :double,
             :value, Quaternion.by_value
    end
  end
end
