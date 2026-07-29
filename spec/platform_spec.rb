# frozen_string_literal: true

RSpec.describe Assimp::Native::Platform do
  it "normalizes Ruby CPU and OS names to gem platform tags" do
    expect(described_class.tag(cpu: "arm64", os: "darwin25")).to eq("arm64-darwin")
    expect(described_class.tag(cpu: "x86_64", os: "darwin25")).to eq("x86_64-darwin")
    expect(described_class.tag(cpu: "amd64", os: "linux-gnu")).to eq("x86_64-linux")
    expect(described_class.tag(cpu: "aarch64", os: "linux-gnu")).to eq("aarch64-linux")
    expect(described_class.tag(cpu: "x64", os: "mingw32")).to eq("x64-mingw-ucrt")
  end

  it "uses loadable Assimp sonames for each platform family" do
    expect(described_class.library_names(os: "darwin25")).to include("libassimp.5.dylib")
    expect(described_class.library_names(os: "linux-gnu")).to include("libassimp.so.5")
    expect(described_class.library_names(os: "mingw32")).to include("assimp.dll")
  end

  it "uses stable packaged library names independent of the compiler" do
    expect(described_class.packaged_library_name(os: "darwin25")).to eq("libassimp.5.dylib")
    expect(described_class.packaged_library_name(os: "linux-gnu")).to eq("libassimp.so.5")
    expect(described_class.packaged_library_name(os: "mingw32")).to eq("assimp.dll")
  end
end
