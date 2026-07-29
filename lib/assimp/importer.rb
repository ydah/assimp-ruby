# frozen_string_literal: true

module Assimp
  class Importer
    def initialize(native: Native)
      @native = native
    end

    def import(source, process: :realtime, hint: nil)
      with_native_scene(source, process:, hint:) { |pointer| SceneCopier.new(native: @native).copy(pointer) }
    end

    def open(source, process: :realtime, hint: nil)
      raise ArgumentError, "Assimp.open requires a block" unless block_given?

      raw = nil
      with_native_scene(source, process:, hint:) do |pointer|
        raw = RawScene.new(pointer)
        yield raw
      ensure
        raw&.invalidate!
      end
    end

    private

    def with_native_scene(source, process:, hint:)
      input = ImportSource.new(source, hint:)
      flags = PostProcess.flags(process)
      @native.load!
      pointer, input_memory = acquire(input, flags)
      begin
        if pointer.null?
          message = @native.aiGetErrorString
          raise ImportError, message.nil? || message.empty? ? "Assimp import failed" : message
        end

        yield pointer
      ensure
        @native.aiReleaseImport(pointer) unless pointer.null?
        input_memory&.free
      end
    end

    def acquire(input, flags)
      return [@native.aiImportFile(input.path, flags), nil] if input.path?

      memory = FFI::MemoryPointer.new(:char, input.bytes.bytesize)
      memory.autorelease = false
      memory.put_bytes(0, input.bytes)
      [@native.aiImportFileFromMemory(memory, input.bytes.bytesize, flags, input.hint), memory]
    end
  end
end
