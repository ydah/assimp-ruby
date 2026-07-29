# frozen_string_literal: true

RSpec.describe "Assimp 5.x copier compatibility" do
  it "uses the legacy animation key strides before Assimp 5.4" do
    copier = Assimp::AnimationCopier.new(native: double(version: [5, 3, 0]))
    vector_pointer = FFI::MemoryPointer.new(:char, Assimp::Native::LegacyVectorKey.size * 2)
    first_vector = Assimp::Native::LegacyVectorKey.new(vector_pointer)
    second_vector = Assimp::Native::LegacyVectorKey.new(vector_pointer + Assimp::Native::LegacyVectorKey.size)
    first_vector[:time] = 1.0
    first_vector[:value][:x] = 1.0
    second_vector[:time] = 2.0
    second_vector[:value][:y] = 1.0

    quaternion_pointer = FFI::MemoryPointer.new(:char, Assimp::Native::LegacyQuatKey.size * 2)
    first_quaternion = Assimp::Native::LegacyQuatKey.new(quaternion_pointer)
    second_quaternion = Assimp::Native::LegacyQuatKey.new(
      quaternion_pointer + Assimp::Native::LegacyQuatKey.size
    )
    first_quaternion[:time] = 1.0
    first_quaternion[:value][:w] = 1.0
    second_quaternion[:time] = 2.0
    second_quaternion[:value][:z] = 1.0

    vector_keys = copier.send(:vector_keys, vector_pointer, 2)
    quaternion_keys = copier.send(:quaternion_keys, quaternion_pointer, 2)

    expect(vector_keys.map(&:first)).to eq([1.0, 2.0])
    expect(vector_keys.last.last.to_a).to eq([0.0, 1.0, 0.0])
    expect(quaternion_keys.map(&:first)).to eq([1.0, 2.0])
    expect(quaternion_keys.last.last.to_a).to eq([0.0, 0.0, 1.0, 0.0])
  end

  it "ignores Assimp's NGON marker when selecting triangle topology" do
    copier = Assimp::MeshCopier.new(native: double(version: [5, 4, 0]))

    expect(copier.send(:primitive, 0x4 | 0x10)).to eq(:triangles)
  end

  it "resolves FBX embedded images referenced by filename" do
    texture = Assimp::EmbeddedTexture.new(
      width: 4, height: 0, format_hint: "png", filename: "..\\images\\albedo.png", bytes: "\x89PNG".b
    )
    copier = Assimp::MaterialCopier.new(native: double, embedded_textures: [texture])

    expect(copier.send(:embedded_index, "albedo.png")).to eq(0)
  end
end
