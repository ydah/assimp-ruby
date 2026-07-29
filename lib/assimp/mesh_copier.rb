# frozen_string_literal: true

module Assimp
  class MeshCopier
    VECTOR_SIZE = Native::Vector3D.size
    UV_BATCH_SIZE = 1024
    PRIMITIVES = {
      0x1 => :points,
      0x2 => :lines,
      0x4 => :triangles,
      0x8 => :polygons
    }.freeze

    def initialize(native: Native)
      @bone_type = native.version[1].zero? ? Native::LegacyBone : Native::Bone
    end

    def copy(pointer)
      source = Native::Mesh.new(pointer)
      vertex_count = source[:num_vertices]
      positions = NativeReader.bytes(source[:vertices], VECTOR_SIZE * vertex_count)
      normals = optional_vectors(source[:normals], vertex_count)

      Mesh.new(
        name: source[:name].to_s,
        material_index: source[:material_index],
        primitive: primitive(source[:primitive_types]),
        positions:,
        normals:,
        tangents: copy_tangents(source, normals, vertex_count),
        uv_sets: copy_uv_sets(source, vertex_count),
        colors: optional_colors(source[:colors][0], vertex_count),
        indices: copy_indices(source, vertex_count),
        bones: copy_bones(source),
        vertex_count:,
        aabb: bounds(positions, vertex_count)
      )
    end

    private

    def optional_vectors(pointer, count)
      return nil if pointer.null?

      NativeReader.bytes(pointer, VECTOR_SIZE * count)
    end

    def optional_colors(pointer, count)
      return nil if pointer.null?

      NativeReader.bytes(pointer, Native::Color4D.size * count)
    end

    def primitive(flags)
      geometry_flags = flags & 0x0f
      return PRIMITIVES.fetch(geometry_flags) if PRIMITIVES.key?(geometry_flags)
      return :unknown if geometry_flags.zero?

      :mixed
    end

    def copy_uv_sets(source, vertex_count)
      (0...8).filter_map do |set_index|
        pointer = source[:texture_coords][set_index]
        next if pointer.null?

        extract_uv(pointer, vertex_count)
      end
    end

    def extract_uv(pointer, vertex_count)
      output = String.new(capacity: vertex_count * 8, encoding: Encoding::BINARY)
      (0...vertex_count).step(UV_BATCH_SIZE) do |start|
        count = [UV_BATCH_SIZE, vertex_count - start].min
        values = pointer.get_array_of_float(start * VECTOR_SIZE, count * 3)
        output << values.each_slice(3).flat_map { |x, y, _z| [x, y] }.pack("e*")
      end
      output.freeze
    end

    def copy_tangents(source, normals, vertex_count)
      tangents = source[:tangents]
      bitangents = source[:bitangents]
      return nil if tangents.null? || bitangents.null?

      normal_values = normals&.unpack("e*")
      tangent_values = tangents.read_array_of_float(vertex_count * 3)
      bitangent_values = bitangents.read_array_of_float(vertex_count * 3)
      values = vertex_count.times.flat_map do |index|
        offset = index * 3
        tangent = tangent_values.slice(offset, 3)
        normal = normal_values&.slice(offset, 3)
        bitangent = bitangent_values.slice(offset, 3)
        tangent << handedness(normal, tangent, bitangent)
      end
      values.pack("e*").freeze
    end

    def handedness(normal, tangent, bitangent)
      return 1.0 unless normal

      cross_x = (normal[1] * tangent[2]) - (normal[2] * tangent[1])
      cross_y = (normal[2] * tangent[0]) - (normal[0] * tangent[2])
      cross_z = (normal[0] * tangent[1]) - (normal[1] * tangent[0])
      dot = (cross_x * bitangent[0]) + (cross_y * bitangent[1]) + (cross_z * bitangent[2])
      dot.negative? ? -1.0 : 1.0
    end

    def copy_indices(source, vertex_count)
      values = source[:num_faces].times.flat_map do |face_index|
        face = NativeReader.struct_at(source[:faces], Native::Face, face_index)
        indices = face[:indices].read_array_of_uint(face[:num_indices])
        invalid = indices.find { |index| index >= vertex_count }
        raise ImportError, "mesh face references vertex #{invalid}, but has #{vertex_count} vertices" if invalid

        indices
      end
      values.pack("L<*").freeze
    end

    def copy_bones(source)
      NativeReader.pointers(source[:bones], source[:num_bones]).map do |pointer|
        bone = @bone_type.new(pointer)
        weights = bone[:num_weights].times.map do |index|
          weight = NativeReader.struct_at(bone[:weights], Native::VertexWeight, index)
          [weight[:vertex_id], weight[:weight]].freeze
        end.freeze
        Bone.new(
          name: bone[:name].to_s.freeze,
          offset_matrix: bone[:offset_matrix].to_column_major.freeze,
          weights:
        )
      end.freeze
    end

    def bounds(positions, vertex_count)
      return AABB.new(min: Vec3.new(0.0, 0.0, 0.0), max: Vec3.new(0.0, 0.0, 0.0)) if vertex_count.zero?

      minimum = [Float::INFINITY, Float::INFINITY, Float::INFINITY]
      maximum = [-Float::INFINITY, -Float::INFINITY, -Float::INFINITY]
      positions.unpack("e*").each_slice(3) do |values|
        3.times do |axis|
          minimum[axis] = values[axis] if values[axis] < minimum[axis]
          maximum[axis] = values[axis] if values[axis] > maximum[axis]
        end
      end
      AABB.new(min: Vec3.new(*minimum), max: Vec3.new(*maximum))
    end
  end
end
