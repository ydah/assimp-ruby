# frozen_string_literal: true

RSpec.describe Assimp::EmbeddedTexture do
  it "retains compressed bytes" do
    texture = described_class.new(
      width: 4, height: 0, format_hint: "png", filename: "image.png", bytes: "\x89PNG".b
    )

    expect(texture).to be_compressed
    expect(texture.bytes).to eq("\x89PNG".b)
    expect(texture.bytes).to be_frozen
  end

  it "validates uncompressed BGRA data size" do
    expect do
      described_class.new(width: 2, height: 2, format_hint: "rgba8888", filename: "", bytes: "\0".b)
    end.to raise_error(ArgumentError, /expected 16/)
  end
end
