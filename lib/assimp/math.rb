# frozen_string_literal: true

module Assimp
  Vec3 = Data.define(:x, :y, :z) do
    def to_a
      [x, y, z]
    end
  end

  Quat = Data.define(:x, :y, :z, :w) do
    def to_a
      [x, y, z, w]
    end
  end

  AABB = Data.define(:min, :max)

  module Matrix
    IDENTITY = [
      1.0, 0.0, 0.0, 0.0,
      0.0, 1.0, 0.0, 0.0,
      0.0, 0.0, 1.0, 0.0,
      0.0, 0.0, 0.0, 1.0
    ].freeze

    module_function

    def multiply(left, right)
      Array.new(16) do |offset|
        column = offset / 4
        row = offset % 4
        4.times.sum { |index| left[(index * 4) + row] * right[(column * 4) + index] }
      end.freeze
    end
  end
end
