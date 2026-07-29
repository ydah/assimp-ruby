# frozen_string_literal: true

module Assimp
  class RawScene
    class View
      attr_reader :native_type

      def initialize(owner, native_type, pointer)
        @owner = owner
        @native_type = native_type
        @pointer = pointer
      end

      def [](field)
        native[field]
      end

      def to_ptr
        ensure_valid!
        @pointer
      end

      def inspect
        state = @owner.valid? ? "valid" : "released"
        "#<#{self.class.name} #{@native_type.name} #{state}>"
      end

      private

      def native
        ensure_valid!
        @native_type.new(@pointer)
      end

      def ensure_valid!
        return if @owner.valid?

        raise ReleasedError, "raw view is only valid inside the Assimp.open block"
      end
    end

    def initialize(pointer)
      @pointer = pointer
      @valid = true
    end

    def valid?
      @valid
    end

    def native
      ensure_valid!
      View.new(self, Native::Scene, @pointer)
    end

    def pointer
      ensure_valid!
      @pointer
    end

    def meshes
      source = native_struct
      NativeReader.pointers(source[:meshes], source[:num_meshes]).map do |item|
        View.new(self, Native::Mesh, item)
      end
    end

    def materials
      source = native_struct
      NativeReader.pointers(source[:materials], source[:num_materials]).map do |item|
        View.new(self, Native::Material, item)
      end
    end

    def root
      node_pointer = native_struct[:root_node]
      node_pointer.null? ? nil : View.new(self, Native::Node, node_pointer)
    end

    def invalidate!
      @valid = false
      @pointer = nil
      self
    end

    private

    def native_struct
      ensure_valid!
      Native::Scene.new(@pointer)
    end

    def ensure_valid!
      raise ReleasedError, "raw scene is only valid inside the Assimp.open block" unless valid?
    end
  end
end
