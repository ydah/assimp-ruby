# frozen_string_literal: true

module Assimp
  class Node
    attr_reader :name, :matrix, :children, :mesh_indices

    def initialize(name:, matrix:, children:, mesh_indices:)
      @name = String(name).dup.freeze
      @matrix = matrix.map { |value| Float(value) }.freeze
      raise ArgumentError, "node matrix must contain 16 values" unless @matrix.length == 16

      @children = children.freeze
      @mesh_indices = mesh_indices.map { |index| Integer(index) }.freeze
      freeze
    end

    def find(name)
      target = String(name)
      stack = [self]
      until stack.empty?
        node = stack.pop
        return node if node.name == target

        stack.concat(node.children.reverse)
      end
      nil
    end
  end
end
