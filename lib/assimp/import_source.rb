# frozen_string_literal: true

module Assimp
  class ImportSource
    MAX_MEMORY_SIZE = (2**32) - 1

    attr_reader :path, :bytes, :hint

    def initialize(source, hint:)
      @hint = normalize_hint(hint)
      if path_source?(source)
        @path = source.respond_to?(:to_path) ? source.to_path : source
      else
        @bytes = read_bytes(source)
        raise ArgumentError, "hint is required for memory imports" unless @hint
        raise ArgumentError, "memory source cannot be empty" if @bytes.empty?
        raise ArgumentError, "memory import exceeds Assimp's 32-bit size limit" if @bytes.bytesize > MAX_MEMORY_SIZE
      end
    end

    def path?
      !path.nil?
    end

    private

    def path_source?(source)
      return true if source.respond_to?(:to_path)
      return false unless source.is_a?(String)
      return false if source.include?("\0")
      return true if File.file?(source)

      hint.nil?
    rescue SystemCallError
      hint.nil?
    end

    def read_bytes(source)
      value = source.respond_to?(:read) ? source.read : source
      raise ArgumentError, "memory source must be a String or respond to #read" unless value.is_a?(String)

      value.dup.force_encoding(Encoding::BINARY).freeze
    end

    def normalize_hint(value)
      return nil if value.nil?

      normalized = value.to_s.delete_prefix(".").downcase
      raise ArgumentError, "hint cannot be empty" if normalized.empty?

      normalized.freeze
    end
  end
end
