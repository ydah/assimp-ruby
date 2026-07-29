# frozen_string_literal: true

RSpec.describe Assimp::PostProcess do
  describe ".flags" do
    it "expands the realtime preset" do
      expected = %i[
        triangulate join_identical_vertices gen_smooth_normals calc_tangent_space
        limit_bone_weights improve_cache_locality sort_by_p_type
      ].reduce(0) { |flags, name| flags | Assimp::POST_PROCESS.fetch(name) }

      expect(described_class.flags(:realtime)).to eq(expected)
    end

    it "combines explicit flags" do
      expect(described_class.flags(%i[triangulate flip_uvs])).to eq(0x8 | 0x80_0000)
    end

    it "rejects unknown flags and presets" do
      expect { described_class.flags([:explode]) }.to raise_error(ArgumentError, /explode/)
      expect { described_class.flags(:quality) }.to raise_error(ArgumentError, /quality/)
    end
  end
end
