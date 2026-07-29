# frozen_string_literal: true

module Assimp
  Channel = Data.define(:node_name, :position_keys, :rotation_keys, :scaling_keys)

  class Animation
    DEFAULT_TICKS_PER_SECOND = 25.0

    attr_reader :name, :duration_ticks, :ticks_per_second, :channels

    def initialize(name:, duration_ticks:, ticks_per_second:, channels:)
      @name = String(name).dup.freeze
      @duration_ticks = Float(duration_ticks)
      @ticks_per_second = Float(ticks_per_second)
      @channels = channels.freeze
      freeze
    end

    def effective_ticks_per_second
      ticks_per_second.positive? ? ticks_per_second : DEFAULT_TICKS_PER_SECOND
    end

    def duration_seconds
      duration_ticks / effective_ticks_per_second
    end
  end
end
