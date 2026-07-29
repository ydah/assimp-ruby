# frozen_string_literal: true

RSpec.describe Assimp::Native do
  it "matches the Assimp 5.4 ABI on 64-bit platforms" do
    skip "64-bit ABI assertion" unless FFI::Pointer.size == 8

    expect(described_class::HEADER_LAYOUTS.length).to eq(42)
    described_class::HEADER_LAYOUTS.each do |name, (size, offsets)|
      class_name = name == "aiString" ? "StringValue" : name.delete_prefix("ai")
      native_class = described_class.const_get(class_name)
      expect(native_class.size).to eq(size), name
      offsets.each { |field, offset| expect(native_class.offset_of(field)).to eq(offset), "#{name}.#{field}" }
    end

    expect(described_class::LegacyBone.size).to eq(1104)
    expect(described_class::LegacyVectorKey.size).to eq(24)
    expect(described_class::LegacyQuatKey.size).to eq(24)
  end

  it "transposes Assimp matrices to column-major order" do
    matrix = described_class::Matrix4x4.new
    described_class::Matrix4x4::FIELDS.each_with_index { |field, index| matrix[field] = index + 1 }

    expect(matrix.to_column_major).to eq([
      1.0, 5.0, 9.0, 13.0,
      2.0, 6.0, 10.0, 14.0,
      3.0, 7.0, 11.0, 15.0,
      4.0, 8.0, 12.0, 16.0
    ])
  end
end
