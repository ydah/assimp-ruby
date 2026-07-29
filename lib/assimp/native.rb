# frozen_string_literal: true

require "ffi"
require "rbconfig"
require "thread"
require_relative "native/platform"
require_relative "native/types"

module Assimp
  module Native
    extend FFI::Library

    ENVIRONMENT_KEY = "ASSIMP_LIBRARY_PATH"
    REQUIRED_MAJOR = 5
    LOAD_MUTEX = Mutex.new

    class << self
      def load!
        return self if @loaded

        LOAD_MUTEX.synchronize do
          return self if @loaded

          ffi_lib(resolve_library)
          attach_api
          verify_version!
          @loaded = true
        end
        self
      rescue FFI::NotFoundError, LoadError => e
        raise LibraryError, "could not load Assimp 5.x: #{e.message}"
      end

      def loaded?
        @loaded == true
      end

      def version
        load!
        [aiGetVersionMajor, aiGetVersionMinor, @version_patch ? aiGetVersionPatch : 0]
      end

      def revision
        load!
        aiGetVersionRevision
      end

      def supports_extension?(extension)
        load!
        aiIsExtensionSupported(normalize_extension(extension)) != 0
      end

      def extension_list
        load!
        output = StringValue.new
        aiGetExtensionList(output)
        output.to_s.split(";").map { |extension| extension.delete_prefix("*.") }.freeze
      end

      def library_candidates
        explicit = ENV[ENVIRONMENT_KEY]
        return [File.expand_path(explicit)] if explicit && !explicit.empty?

        packaged = packaged_library_candidates.select { |path| File.file?(path) }
        packaged + platform_library_names
      end

      private

      def resolve_library
        explicit = ENV[ENVIRONMENT_KEY]
        if explicit && !File.file?(File.expand_path(explicit))
          raise LoadError, "#{ENVIRONMENT_KEY} does not point to a file: #{File.expand_path(explicit)}"
        end

        library_candidates.find { |candidate| loadable?(candidate) } ||
          raise(LoadError, missing_library_message)
      end

      def loadable?(candidate)
        flags = FFI::DynamicLibrary::RTLD_LAZY | FFI::DynamicLibrary::RTLD_LOCAL
        FFI::DynamicLibrary.open(candidate, flags)
        true
      rescue LoadError
        false
      end

      def packaged_library_candidates
        platform = Platform.tag
        roots = $LOAD_PATH.map { |path| File.join(path, "assimp", "native") }
        roots.flat_map do |root|
          Platform.library_names.flat_map do |name|
            [File.join(root, platform, name), File.join(root, name)]
          end
        end
      end

      def platform_library_names
        ["assimp", *Platform.library_names]
      end

      def attach_api
        attach_function :aiImportFile, %i[string uint], :pointer, blocking: true
        attach_function :aiImportFileFromMemory, %i[pointer uint uint string], :pointer, blocking: true
        attach_function :aiReleaseImport, [:pointer], :void
        attach_function :aiGetErrorString, [], :string
        attach_function :aiGetVersionMajor, [], :uint
        attach_function :aiGetVersionMinor, [], :uint
        attach_function :aiGetVersionRevision, [], :uint
        @version_patch = attach_optional_function(:aiGetVersionPatch, [], :uint)
        attach_function :aiIsExtensionSupported, [:string], :int
        attach_function :aiGetExtensionList, [:pointer], :void

        attach_function :aiGetMaterialProperty, %i[pointer string uint uint pointer], :int
        attach_function :aiGetMaterialColor, %i[pointer string uint uint pointer], :int
        attach_function :aiGetMaterialFloatArray, %i[pointer string uint uint pointer pointer], :int
        attach_function :aiGetMaterialIntegerArray, %i[pointer string uint uint pointer pointer], :int
        attach_function :aiGetMaterialString, %i[pointer string uint uint pointer], :int
        attach_function :aiGetMaterialTextureCount, %i[pointer int], :uint
        attach_function :aiGetMaterialTexture,
                        %i[pointer int uint pointer pointer pointer pointer pointer pointer pointer], :int
      end

      def attach_optional_function(name, arguments, result)
        attach_function(name, arguments, result)
        true
      rescue FFI::NotFoundError
        false
      end

      def normalize_extension(extension)
        value = String(extension)
        value.start_with?(".") ? value : ".#{value}"
      end

      def verify_version!
        major = aiGetVersionMajor
        return if major == REQUIRED_MAJOR

        raise IncompatibleLibraryError, "Assimp #{REQUIRED_MAJOR}.x is required, found #{major}.x"
      end

      def missing_library_message
        "set #{ENVIRONMENT_KEY} or install a compatible libassimp shared library"
      end
    end
  end
end
