# frozen_string_literal: true

require_relative "native/generated"

module Assimp
  POST_PROCESS = Native::POST_PROCESS

  PROCESS_PRESETS = {
    none: [].freeze,
    fast: %i[triangulate join_identical_vertices gen_normals].freeze,
    realtime: %i[
      triangulate join_identical_vertices gen_smooth_normals calc_tangent_space
      limit_bone_weights improve_cache_locality sort_by_p_type
    ].freeze
  }.freeze

  module PostProcess
    module_function

    def flags(value)
      names = value.is_a?(Symbol) ? preset(value) : Array(value)
      names.reduce(0) do |result, name|
        result | POST_PROCESS.fetch(name.to_sym) do
          raise ArgumentError, "unknown post-process flag #{name.inspect}"
        end
      end
    end

    def preset(name)
      PROCESS_PRESETS.fetch(name) do
        raise ArgumentError, "unknown post-process preset #{name.inspect}"
      end
    end
  end
end
