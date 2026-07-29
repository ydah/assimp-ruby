# frozen_string_literal: true

module Assimp
  class AnimationCopier
    def initialize(native: Native)
      current_keys = native.version[1] >= 4
      @vector_key_type = current_keys ? Native::VectorKey : Native::LegacyVectorKey
      @quaternion_key_type = current_keys ? Native::QuatKey : Native::LegacyQuatKey
    end

    def copy(pointer)
      source = Native::Animation.new(pointer)
      channels = NativeReader.pointers(source[:channels], source[:num_channels]).map do |channel_pointer|
        copy_channel(channel_pointer)
      end.freeze
      Animation.new(
        name: source[:name].to_s,
        duration_ticks: source[:duration],
        ticks_per_second: source[:ticks_per_second],
        channels:
      )
    end

    private

    def copy_channel(pointer)
      source = Native::NodeAnim.new(pointer)
      Channel.new(
        node_name: source[:node_name].to_s.freeze,
        position_keys: vector_keys(source[:position_keys], source[:num_position_keys]),
        rotation_keys: quaternion_keys(source[:rotation_keys], source[:num_rotation_keys]),
        scaling_keys: vector_keys(source[:scaling_keys], source[:num_scaling_keys])
      )
    end

    def vector_keys(pointer, count)
      count.times.map do |index|
        key = NativeReader.struct_at(pointer, @vector_key_type, index)
        [key[:time], Vec3.new(*key[:value].to_a)].freeze
      end.freeze
    end

    def quaternion_keys(pointer, count)
      count.times.map do |index|
        key = NativeReader.struct_at(pointer, @quaternion_key_type, index)
        [key[:time], Quat.new(*key[:value].to_a)].freeze
      end.freeze
    end
  end
end
