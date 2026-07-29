# frozen_string_literal: true

module Assimp
  class MaterialCopier
    PROPERTY_FLOAT = 0x1
    PROPERTY_DOUBLE = 0x2
    PROPERTY_STRING = 0x3
    PROPERTY_INTEGER = 0x4
    PROPERTY_BUFFER = 0x5

    TEXTURE_TYPES = {
      diffuse: 1, specular: 2, ambient: 3, emissive: 4, height: 5, normals: 6,
      shininess: 7, opacity: 8, displacement: 9, lightmap: 10, reflection: 11,
      base_color: 12, normal_camera: 13, emission_color: 14, metalness: 15,
      roughness: 16, ao: 17, unknown: 18, sheen: 19, clearcoat: 20, transmission: 21
    }.freeze
    WRAP_MODES = { 0 => :wrap, 1 => :clamp, 2 => :mirror, 3 => :decal }.freeze

    def initialize(native: Native, embedded_textures: [])
      @native = native
      @embedded_texture_indices = embedded_texture_indices(embedded_textures)
    end

    def copy(pointer)
      properties = copy_properties(pointer)
      textures = copy_textures(pointer)
      shininess = scalar(properties, "$mat.shininess")
      Material.new(
        name: properties.fetch(["?mat.name", 0, 0], ""),
        base_color: color(properties, "$clr.base") || color(properties, "$clr.diffuse") || [1.0, 1.0, 1.0, 1.0],
        metallic: scalar(properties, "$mat.metallicFactor") || texture_default(textures, :metalness, 0.0),
        roughness: scalar(properties, "$mat.roughnessFactor") ||
                   texture_default(textures, :roughness, roughness_from(shininess)),
        shininess:,
        opacity: scalar(properties, "$mat.opacity") || 1.0,
        two_sided: (scalar(properties, "$mat.twosided") || 0).to_i != 0,
        textures:,
        properties:
      )
    end

    private

    def copy_properties(pointer)
      material = Native::Material.new(pointer)
      NativeReader.pointers(material[:properties], material[:num_properties]).each_with_object({}) do |property_pointer, result|
        property = Native::MaterialProperty.new(property_pointer)
        key = [property[:key].to_s.freeze, property[:semantic], property[:index]].freeze
        result[key] = decode_property(property)
      end.freeze
    end

    def decode_property(property)
      pointer = property[:data]
      length = property[:data_length]
      case property[:type]
      when PROPERTY_FLOAT then collapse(pointer.read_array_of_float(length / FFI.type_size(:float)))
      when PROPERTY_DOUBLE then collapse(pointer.read_array_of_double(length / FFI.type_size(:double)))
      when PROPERTY_STRING then Native::StringValue.new(pointer).to_s.freeze
      when PROPERTY_INTEGER then collapse(pointer.read_array_of_int(length / FFI.type_size(:int)))
      when PROPERTY_BUFFER then NativeReader.bytes(pointer, length)
      else NativeReader.bytes(pointer, length)
      end
    end

    def collapse(values)
      return values.first if values.one?

      values.freeze
    end

    def scalar(properties, key)
      value = properties[[key, 0, 0]]
      value.is_a?(Array) ? value.first : value
    end

    def color(properties, key)
      value = properties[[key, 0, 0]]
      return unless value

      values = Array(value).map(&:to_f)
      values << 1.0 if values.length == 3
      values.first(4).freeze
    end

    def texture_default(textures, type, fallback)
      textures.key?([type, 0]) ? 1.0 : fallback
    end

    def roughness_from(shininess)
      return 1.0 unless shininess

      Math.sqrt(2.0 / (shininess.to_f + 2.0)).clamp(0.0, 1.0)
    end

    def copy_textures(material_pointer)
      TEXTURE_TYPES.each_with_object({}) do |(name, type), result|
        @native.aiGetMaterialTextureCount(material_pointer, type).times do |index|
          reference = copy_texture(material_pointer, type, index)
          result[[name, index].freeze] = reference if reference
        end
      end.freeze
    end

    def copy_texture(material, type, index)
      path = Native::StringValue.new
      mapping = FFI::MemoryPointer.new(:int)
      uv_index = FFI::MemoryPointer.new(:uint)
      blend = FFI::MemoryPointer.new(:float)
      operation = FFI::MemoryPointer.new(:int)
      modes = FFI::MemoryPointer.new(:int, 2)
      flags = FFI::MemoryPointer.new(:uint)
      status = @native.aiGetMaterialTexture(
        material, type, index, path, mapping, uv_index, blend, operation, modes, flags
      )
      return unless status.zero?

      texture_path = path.to_s.freeze
      TextureRef.new(
        path: texture_path,
        embedded_index: embedded_index(texture_path),
        uv_index: uv_index.read_uint,
        wrap: modes.read_array_of_int(2).map { |mode| WRAP_MODES.fetch(mode, :unknown) }.freeze
      )
    end

    def embedded_texture_indices(textures)
      textures.each_with_index.each_with_object({}) do |(texture, index), result|
        next if texture.filename.empty?

        normalized = texture.filename.tr("\\", "/")
        result[texture.filename] = index
        result[normalized] = index
        result[File.basename(normalized)] = index
      end.freeze
    end

    def embedded_index(path)
      direct = /\A\*(\d+)\z/.match(path)
      return Integer(direct[1]) if direct

      normalized = path.tr("\\", "/")
      @embedded_texture_indices[path] ||
        @embedded_texture_indices[normalized] ||
        @embedded_texture_indices[File.basename(normalized)]
    end
  end
end
