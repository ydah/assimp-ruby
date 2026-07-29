# frozen_string_literal: true

module Assimp
  class Scene
    INCOMPLETE_FLAG = 0x1

    attr_reader :name, :meshes, :materials, :root, :animations, :textures, :flags

    def initialize(name:, meshes:, materials:, root:, animations:, textures:, flags:)
      @name = String(name).dup.freeze
      @meshes = meshes.freeze
      @materials = materials.freeze
      @root = root
      @animations = animations.freeze
      @textures = textures.freeze
      @flags = Integer(flags)
      freeze
    end

    def incomplete?
      (flags & INCOMPLETE_FLAG) != 0
    end

    def find_node(name)
      root&.find(name)
    end

    def each_mesh_instance
      return enum_for(__method__) unless block_given?
      return self unless root

      stack = [[root, Matrix::IDENTITY]]
      until stack.empty?
        node, parent_matrix = stack.pop
        world_matrix = Matrix.multiply(parent_matrix, node.matrix)
        node.mesh_indices.each { |index| yield meshes.fetch(index), world_matrix }
        node.children.reverse_each { |child| stack << [child, world_matrix] }
      end
      self
    end
  end
end
