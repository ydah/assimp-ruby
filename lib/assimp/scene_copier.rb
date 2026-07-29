# frozen_string_literal: true

module Assimp
  class SceneCopier
    def initialize(native: Native)
      @native = native
      @minor_version = native.version[1]
      @mesh_copier = MeshCopier.new(native:)
      @animation_copier = AnimationCopier.new(native:)
      @texture_copier = TextureCopier.new
    end

    def copy(pointer)
      source = Native::Scene.new(pointer)
      textures = map_pointers(source[:textures], source[:num_textures], @texture_copier)
      material_copier = MaterialCopier.new(native: @native, embedded_textures: textures)
      Scene.new(
        name: @minor_version.zero? ? "" : source[:name].to_s,
        meshes: map_pointers(source[:meshes], source[:num_meshes], @mesh_copier),
        materials: map_pointers(source[:materials], source[:num_materials], material_copier),
        root: copy_node(source[:root_node]),
        animations: map_pointers(source[:animations], source[:num_animations], @animation_copier),
        textures:,
        flags: source[:flags]
      )
    end

    private

    def map_pointers(pointer, count, copier)
      NativeReader.pointers(pointer, count).map { |item| copier.copy(item) }.freeze
    end

    def copy_node(pointer)
      return nil if pointer.null?

      source = Native::Node.new(pointer)
      Node.new(
        name: source[:name].to_s,
        matrix: source[:transformation].to_column_major,
        children: NativeReader.pointers(source[:children], source[:num_children]).map { |child| copy_node(child) },
        mesh_indices: source[:num_meshes].zero? ? [] : source[:meshes].read_array_of_uint(source[:num_meshes])
      )
    end
  end
end
