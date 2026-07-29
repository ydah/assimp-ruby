# frozen_string_literal: true

RSpec.describe Assimp do
  it "has a version number" do
    expect(Assimp::VERSION).to match(/\A\d+\.\d+\.\d+\z/)
  end

  it "does not load the native library until an import is requested" do
    expect(Assimp::Native.loaded?).to be(false) unless ENV["ASSIMP_LIBRARY_PATH"]
  end

  it "requires a format hint for memory input" do
    expect { Assimp.import("v 0 0 0\0".b) }.to raise_error(ArgumentError, /hint/)
  end

  it "delegates normalized extension capability checks" do
    native = class_double(Assimp::Native).as_stubbed_const
    allow(native).to receive(:supports_extension?).with("obj").and_return(true)

    expect(described_class.supports?("obj")).to be(true)
  end
end
