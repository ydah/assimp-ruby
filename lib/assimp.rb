# frozen_string_literal: true

require_relative "assimp/version"
require_relative "assimp/errors"
require_relative "assimp/post_process"
require_relative "assimp/math"
require_relative "assimp/mesh"
require_relative "assimp/node"
require_relative "assimp/material"
require_relative "assimp/animation"
require_relative "assimp/embedded_texture"
require_relative "assimp/scene"
require_relative "assimp/native"
require_relative "assimp/native_reader"
require_relative "assimp/mesh_copier"
require_relative "assimp/material_copier"
require_relative "assimp/animation_copier"
require_relative "assimp/texture_copier"
require_relative "assimp/scene_copier"
require_relative "assimp/import_source"
require_relative "assimp/raw_scene"
require_relative "assimp/importer"

module Assimp
  class << self
    def import(source, process: :realtime, hint: nil)
      Importer.new.import(source, process:, hint:)
    end

    def open(source, process: :realtime, hint: nil, &block)
      Importer.new.open(source, process:, hint:, &block)
    end

    def native_version
      Native.version
    end

    def supports?(extension)
      Native.supports_extension?(extension)
    end

    def supported_extensions
      Native.extension_list
    end
  end
end
