# frozen_string_literal: true

require "ffi/clang"
require "open3"

class BindingGenerator
  ROOT = File.expand_path("..", __dir__)
  RUBY_OUTPUT = File.join(ROOT, "lib", "assimp", "native", "generated.rb")
  PROBE_OUTPUT = File.join(__dir__, "layout_probe.c")
  HEADERS = %w[scene.h cimport.h material.h postprocess.h version.h].freeze
  INTEGER_TYPES = {
    type_char_u: :char,
    type_char_s: :char,
    type_schar: :int8,
    type_uchar: :uchar,
    type_short: :int16,
    type_ushort: :uint16,
    type_int: :int,
    type_uint: :uint,
    type_long: :long,
    type_ulong: :ulong,
    type_longlong: :int64,
    type_ulonglong: :uint64
  }.freeze
  CLASS_NAMES = { "aiString" => "StringValue" }.freeze
  FIELD_NAMES = {
    ["aiTexture", "achFormatHint"] => "format_hint",
    ["aiTexture", "pcData"] => "data"
  }.freeze

  def initialize
    @include_dir = locate_include_dir
    @config_include_dir = locate_config_include_dir
    @translation_units = HEADERS.map { |header| parse(header) }
    verify_supported_headers!
  end

  def run(check: false)
    outputs = { RUBY_OUTPUT => render_ruby, PROBE_OUTPUT => render_probe }
    if check
      stale = outputs.filter_map { |path, content| path unless File.binread(path) == content }
      abort "generated bindings are stale: #{stale.join(", ")}" unless stale.empty?
      return
    end

    outputs.each { |path, content| File.binwrite(path, content) }
  end

  private

  def locate_include_dir
    explicit = ENV["ASSIMP_INCLUDE_DIR"]
    candidates = [
      explicit,
      pkg_config_include_dir,
      "/opt/homebrew/include",
      "/usr/local/include",
      "/usr/include"
    ].compact
    candidates.find { |directory| File.file?(File.join(directory, "assimp", "scene.h")) } ||
      abort("Assimp headers were not found; set ASSIMP_INCLUDE_DIR")
  end

  def locate_config_include_dir
    explicit = ENV["ASSIMP_CONFIG_INCLUDE_DIR"]
    candidates = [explicit, @include_dir].compact
    candidates.find { |directory| File.file?(File.join(directory, "assimp", "config.h")) } ||
      abort("Assimp config.h was not found; set ASSIMP_CONFIG_INCLUDE_DIR")
  end

  def pkg_config_include_dir
    output, status = Open3.capture2("pkg-config", "--variable=includedir", "assimp")
    output.strip if status.success?
  rescue Errno::ENOENT
    nil
  end

  def parse(header)
    path = File.join(@include_dir, "assimp", header)
    unit = FFI::Clang::Index.new.parse_translation_unit(
      path, ["-x", "c", "-I#{@config_include_dir}", "-I#{@include_dir}"]
    )
    errors = unit.diagnostics.select { |diagnostic| %i[error fatal].include?(diagnostic.severity) }
    abort errors.map(&:spelling).join("\n") unless errors.empty?

    unit
  end

  def declarations(kind)
    @translation_units.flat_map do |unit|
      unit.cursor.each.filter_map do |cursor, _parent|
        next unless cursor.kind == kind
        next unless cursor.location.file.to_s.start_with?(File.join(@include_dir, "assimp"))

        cursor
      end
    end
  end

  def records
    declarations(:cursor_struct)
      .select { |cursor| cursor.definition? && cursor.spelling.start_with?("ai") }
      .uniq(&:spelling)
  end

  def enums
    declarations(:cursor_enum_decl)
      .select { |cursor| cursor.definition? && cursor.spelling.start_with?("ai") }
      .uniq(&:spelling)
  end

  def fields(record)
    record.each(false).filter_map do |cursor, _parent|
      cursor if cursor.kind == :cursor_field_decl
    end
  end

  def enum_values(enum)
    enum.each(false).filter_map do |cursor, _parent|
      [cursor.spelling, cursor.enum_value] if cursor.kind == :cursor_enum_constant_decl
    end
  end

  def sorted_records
    remaining = records.to_h { |record| [record.spelling, record] }
    sorted = []
    until remaining.empty?
      ready = remaining.values.select do |record|
        record_dependencies(record).none? { |name| remaining.key?(name) }
      end
      abort "cyclic struct dependency: #{remaining.keys.join(", ")}" if ready.empty?

      ready.sort_by(&:spelling).each do |record|
        sorted << record
        remaining.delete(record.spelling)
      end
    end
    sorted
  end

  def record_dependencies(record)
    fields(record).filter_map do |field|
      type = field.type.canonical
      type = type.element_type.canonical if type.kind == :type_constant_array
      record_type_name(type) if type.kind == :type_record && record_type_name(type) != record.spelling
    end.uniq
  end

  def verify_supported_headers!
    record_names = records.map(&:spelling)
    required_records = %w[aiScene aiMesh aiBone aiNode aiAnimation aiTexture]
    missing = required_records - record_names
    abort "incomplete Assimp headers: #{missing.join(", ")}" unless missing.empty?

    quat_key = records.find { |record| record.spelling == "aiQuatKey" }
    scene = records.find { |record| record.spelling == "aiScene" }
    unless fields(quat_key).any? { |field| field.spelling == "mInterpolation" } &&
           fields(scene).any? { |field| field.spelling == "mNumSkeletons" }
      abort "Assimp 5.4 headers are required to regenerate bindings"
    end
  end

  def render_ruby
    lines = [
      "# frozen_string_literal: true",
      "",
      "# Generated from Assimp 5.4 headers by generator/generate.rb.",
      "# Do not edit this file directly.",
      "",
      "require \"ffi\"",
      "",
      "module Assimp",
      "  module Native"
    ]
    sorted_records.each { |record| render_record(lines, record) }
    render_enums(lines)
    render_layouts(lines)
    lines.concat ["  end", "end", ""]
    lines.join("\n")
  end

  def render_record(lines, record)
    lines << ""
    lines << "    class #{ruby_class_name(record.spelling)} < FFI::Struct"
    layout = fields(record).flat_map do |field|
      [":#{ruby_field_name(record.spelling, field.spelling)}", ruby_type(field.type, field: true)]
    end
    if layout.empty?
      lines << "    end"
      return
    end

    lines << "      layout #{layout.each_slice(2).map { |pair| pair.join(", ") }.join(",\n             ")}"
    lines << "    end"
  end

  def render_enums(lines)
    lines << ""
    lines << "    ENUMS = {"
    enums.sort_by(&:spelling).each do |enum|
      values = enum_values(enum).map { |name, value| "#{name.inspect} => #{value}" }
      lines << "      #{enum.spelling.inspect} => { #{values.join(", ")} }.freeze,"
    end
    lines << "    }.freeze"
    lines << ""
    lines << "    POST_PROCESS = {"
    post_process = enums.find { |enum| enum.spelling == "aiPostProcessSteps" }
    enum_values(post_process).each do |name, value|
      ruby_name = snake_case(name.delete_prefix("aiProcess_"))
      lines << "      #{ruby_name}: #{format_hex(value & 0xffff_ffff)},"
    end
    lines << "    }.freeze"
  end

  def render_layouts(lines)
    lines << ""
    lines << "    HEADER_LAYOUTS = {"
    sorted_records.each do |record|
      offsets = fields(record).map do |field|
        "#{ruby_field_name(record.spelling, field.spelling)}: #{field.offset_of_field / 8}"
      end
      lines << "      #{record.spelling.inspect} => [#{record.type.sizeof}, { #{offsets.join(", ")} }.freeze],"
    end
    lines << "    }.freeze"
  end

  def render_probe
    lines = [
      "/* Generated from Assimp 5.4 headers by generator/generate.rb. */",
      "/* Do not edit this file directly. */",
      "#include <stddef.h>",
      "#include <stdio.h>",
      "#include <assimp/cimport.h>",
      "#include <assimp/scene.h>",
      "",
      "int main(void) {"
    ]
    sorted_records.each do |record|
      lines << %(  printf("S\\t#{record.spelling}\\t%zu\\n", sizeof(struct #{record.spelling}));)
      fields(record).each do |field|
        ruby_name = ruby_field_name(record.spelling, field.spelling)
        lines << %(  printf("F\\t#{record.spelling}\\t#{ruby_name}\\t%zu\\n", offsetof(struct #{record.spelling}, #{field.spelling}));)
      end
    end
    lines.concat ["  return 0;", "}", ""]
    lines.join("\n")
  end

  def ruby_type(type, field: false)
    canonical = type.canonical
    kind = canonical.kind
    return ":pointer" if kind == :type_pointer
    return ":float" if kind == :type_float
    return ":double" if kind == :type_double
    return ":int" if kind == :type_enum
    return INTEGER_TYPES.fetch(kind).inspect if INTEGER_TYPES.key?(kind)
    return "#{ruby_class_name(record_type_name(canonical))}.by_value" if kind == :type_record
    if kind == :type_constant_array
      return "[#{ruby_type(canonical.element_type, field: true)}, #{canonical.size}]"
    end

    abort "unsupported C type: #{type.spelling} (#{kind}, field=#{field})"
  end

  def ruby_class_name(c_name)
    CLASS_NAMES.fetch(c_name, c_name.delete_prefix("ai"))
  end

  def record_type_name(type)
    type.spelling.delete_prefix("struct ")
  end

  def ruby_field_name(record_name, field_name)
    special = FIELD_NAMES[[record_name, field_name]]
    return special if special

    normalized = field_name.sub(/\Am(?=[A-Z])/, "")
    snake_case(normalized)
  end

  def snake_case(name)
    name
      .gsub("UV", "Uv")
      .gsub(/([A-Z]+)([A-Z][a-z])/, '\1_\2')
      .gsub(/([a-z\d])([A-Z])/, '\1_\2')
      .downcase
  end

  def format_hex(value)
    return value.to_s if value < 16

    groups = value.to_s(16).reverse.scan(/.{1,4}/).map(&:reverse).reverse
    "0x#{groups.join("_")}"
  end
end

BindingGenerator.new.run(check: ARGV.delete("--check"))
