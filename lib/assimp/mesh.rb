# frozen_string_literal: true

module Assimp
  Bone = Data.define(:name, :offset_matrix, :weights)

  class Mesh
    attr_reader :name, :material_index, :primitive, :positions, :normals, :tangents,
                :uv_sets, :colors, :indices, :bones, :vertex_count, :aabb

    def initialize(name:, material_index:, primitive:, positions:, normals:, tangents:, uv_sets:,
                   colors:, indices:, bones:, vertex_count:, aabb:)
      @name = String(name).dup.freeze
      @material_index = Integer(material_index)
      @primitive = primitive.to_sym
      @vertex_count = Integer(vertex_count)
      @positions = packed(positions, @vertex_count * 12, :positions)
      @normals = optional_packed(normals, @vertex_count * 12, :normals)
      @tangents = optional_packed(tangents, @vertex_count * 16, :tangents)
      @uv_sets = uv_sets.map.with_index { |data, index| packed(data, @vertex_count * 8, :"uv#{index}") }.freeze
      @colors = optional_packed(colors, @vertex_count * 16, :colors)
      @indices = packed_multiple(indices, 4, :indices)
      @bones = bones.freeze
      @aabb = aabb
      freeze
    end

    def index_count
      indices.bytesize / 4
    end

    private

    def optional_packed(value, expected_size, field)
      value && packed(value, expected_size, field)
    end

    def packed(value, expected_size, field)
      data = String(value).dup.force_encoding(Encoding::BINARY).freeze
      return data if data.bytesize == expected_size

      raise ArgumentError, "#{field} has #{data.bytesize} bytes, expected #{expected_size}"
    end

    def packed_multiple(value, component_size, field)
      data = String(value).dup.force_encoding(Encoding::BINARY).freeze
      return data if (data.bytesize % component_size).zero?

      raise ArgumentError, "#{field} byte size must be a multiple of #{component_size}"
    end
  end
end
