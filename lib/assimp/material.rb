# frozen_string_literal: true

module Assimp
  TextureRef = Data.define(:path, :embedded_index, :uv_index, :wrap)

  class Material
    attr_reader :name, :base_color, :metallic, :roughness, :shininess, :opacity

    def initialize(name:, base_color:, metallic:, roughness:, shininess:, opacity:, two_sided:,
                   textures:, properties:)
      @name = String(name).dup.freeze
      @base_color = base_color&.map { |value| Float(value) }&.freeze
      @metallic = metallic.nil? ? nil : Float(metallic)
      @roughness = roughness.nil? ? nil : Float(roughness)
      @shininess = shininess.nil? ? nil : Float(shininess)
      @opacity = opacity.nil? ? nil : Float(opacity)
      @two_sided = !!two_sided
      @textures = textures.freeze
      @properties = properties.freeze
      freeze
    end

    def two_sided?
      @two_sided
    end

    def texture(type, index: 0)
      kind = type.to_sym
      texture_index = Integer(index)
      direct = @textures[[kind, texture_index]]
      return direct if direct

      fallback_types(kind).each do |fallback|
        reference = @textures[[fallback, texture_index]]
        return reference if reference
      end
      nil
    end

    def textures(type = nil)
      return @textures.dup.freeze unless type

      kind = type.to_sym
      @textures.each_with_object([]) do |((texture_type, _index), texture), matches|
        matches << texture if texture_type == kind
      end.freeze
    end

    def [](key, semantic: 0, index: 0)
      @properties[[String(key), Integer(semantic), Integer(index)]]
    end

    def properties
      @properties.dup.freeze
    end

    private

    def fallback_types(type)
      case type
      when :diffuse then [:base_color]
      when :base_color then [:diffuse]
      when :emissive then [:emission_color]
      when :emission_color then [:emissive]
      when :normal then %i[normals normal_camera]
      when :normals then [:normal_camera]
      when :metallic then [:metalness]
      when :ambient_occlusion then %i[ao lightmap]
      else []
      end
    end
  end
end
