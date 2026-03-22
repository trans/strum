require "json"
require "yaml"
require "./strum/version"

# Strum - Structured Markdown
#
# Convert between JSON and Markdown documents.
#
# ## Features
#
# - **Bidirectional**: JSON ↔ Markdown
# - **Sections**: Documents with headings, metadata, and content
# - **Configurable formats**: JSON or YAML, compact or multiline
# - **Metadata**: Configurable frontmatter per section
#
# ## Usage
#
# ```
# # JSON structure (simplified for Copious)
# sections = [
#   {
#     "id" => "auth-design",
#     "title" => "Auth Design",
#     "level" => 2,
#     "metadata" => {"kind" => "design", "status" => "proposed"},
#     "content" => "Authentication system design."
#   }
# ]
#
# # Convert to markdown with options
# options = Strum::Options.new(
#   metadata_format: :yaml,
#   metadata_style: :multiline
# )
# markdown = Strum.to_markdown(sections, options)
#
# # Parse markdown back to JSON
# parsed = Strum.parse(markdown_string)
# ```
module Strum
  extend self

  # Configuration options for markdown rendering.
  class Options
    property metadata_format : Symbol  # :json or :yaml
    property metadata_style : Symbol   # :compact or :multiline
    property quote_strings : Bool      # Quote strings in YAML

    def initialize(
      @metadata_format : Symbol = :yaml,
      @metadata_style : Symbol = :multiline,
      @quote_strings : Bool = true
    )
    end
  end

  # Convert JSON sections to Markdown string.
  #
  # ## Parameters
  # - sections: Array of section hashes/namedtuples
  # - options: Rendering options (optional)
  #
  # ## Section structure
  # - id: Section identifier (required)
  # - title: Section title (required)
  # - level: Heading level (default: 2)
  # - metadata: Hash of metadata key-value pairs (optional)
  # - content: Text content (optional)
  def to_markdown(sections : Array, options : Options = Options.new) : String
    sections.map { |section| render_section(section, options) }.join("\n\n")
  end

  # Parse Markdown string to JSON sections.
  #
  # Parses structured markdown with headings, metadata, and content.
  # Supports 4 metadata formats:
  # - Compact JSON: {"kind": "design"}
  # - Compact YAML: {kind: design}
  # - Multiline JSON with delimiters: --- {...} ---
  # - Multiline YAML with delimiters: --- key: value ---
  #
  # ## Returns
  # Array of section hashes with:
  # - id: Section identifier from [brackets]
  # - title: Section title
  # - level: Heading level (1-6)
  # - metadata: Hash of metadata (optional)
  # - content: Text content (optional)
  def parse(markdown : String) : Array(Hash(String, JSON::Any))
    lines = markdown.lines.map(&.rstrip)
    sections = [] of Hash(String, JSON::Any)
    i = 0

    while i < lines.size
      line = lines[i]

      # Check for heading with [id]
      if match = line.match(/^(#+)\s+\[([^\]]+)\]\s+(.+)$/)
        level = match[1].size
        id = match[2].strip
        title = match[3].strip

        # Move past heading
        i += 1

        # Try to parse metadata
        metadata, lines_consumed = parse_metadata_block(lines, i)
        i += lines_consumed

        # Collect content lines until next heading
        content_lines = [] of String
        while i < lines.size
          current_line = lines[i]
          # Stop at any heading
          break if current_line.match(/^#+\s+/)
          content_lines << current_line
          i += 1
        end

        # Build content (strip blank lines from start/end)
        content = content_lines.join("\n").strip
        content = nil if content.empty?

        # Build section hash
        section = {
          "id" => JSON::Any.new(id),
          "title" => JSON::Any.new(title),
          "level" => JSON::Any.new(level.to_i64),
        } of String => JSON::Any

        if metadata
          section["metadata"] = JSON::Any.new(metadata)
        end

        if content
          section["content"] = JSON::Any.new(content)
        end

        sections << section
      else
        i += 1
      end
    end

    sections
  end

  # Render a single section to Markdown.
  private def render_section(section, options : Options) : String
    id = get_value(section, "id", :id, "")
    title = get_value(section, "title", :title, "")
    level = get_value(section, "level", :level, 2).as(Int)
    metadata = get_value(section, "metadata", :metadata, nil)
    content = get_value(section, "content", :content, nil)

    lines = [] of String

    # Heading
    heading_prefix = "#" * level
    lines << "#{heading_prefix} [#{id}] #{title}"

    # Metadata (if present)
    if metadata
      metadata_str = render_metadata(metadata, options)
      unless metadata_str.empty?
        lines << metadata_str
      end
    end

    # Content (simple text)
    if content
      content_text = case content
                     when String
                       content
                     else
                       content.to_s
                     end

      unless content_text.strip.empty?
        lines << ""  # Blank line before content
        lines << content_text.strip
      end
    end

    lines.join("\n")
  end

  # Helper to get values from Hash or NamedTuple.
  private def get_value(obj, str_key, sym_key, default)
    if obj.responds_to?(:[])
      obj[str_key]? || obj[sym_key]? || default
    else
      default
    end
  end

  # Render metadata based on options.
  private def render_metadata(metadata, options : Options) : String
    case options.metadata_format
    when :json
      render_metadata_json(metadata, options)
    when :yaml
      render_metadata_yaml(metadata, options)
    else
      render_metadata_yaml(metadata, options)
    end
  end

  # Render metadata as JSON (compact or multiline).
  private def render_metadata_json(metadata, options : Options) : String
    case metadata
    when Hash
      if options.metadata_style == :multiline
        # Multiline with delimiters and pretty-printing
        lines = ["---"]
        json_str = JSON.build(indent: "  ") do |json|
          json.object do
            metadata.each do |key, value|
              json.field(key.to_s, value)
            end
          end
        end
        lines << json_str
        lines << "---"
        lines.join("\n")
      else
        # Compact single-line
        JSON.build do |json|
          json.object do
            metadata.each do |key, value|
              json.field(key.to_s, value)
            end
          end
        end
      end
    when NamedTuple
      # Convert to hash first
      hash = {} of String => JSON::Any
      metadata.each do |key, value|
        hash[key.to_s] = JSON::Any.new(value)
      end

      if options.metadata_style == :multiline
        # Multiline with delimiters and pretty-printing
        lines = ["---"]
        json_str = JSON.build(indent: "  ") do |json|
          json.object do
            hash.each do |key, value|
              json.field(key, value)
            end
          end
        end
        lines << json_str
        lines << "---"
        lines.join("\n")
      else
        # Compact single-line
        JSON.build do |json|
          json.object do
            hash.each do |key, value|
              json.field(key, value)
            end
          end
        end
      end
    else
      ""
    end
  end

  # Render metadata as YAML (compact or multiline).
  private def render_metadata_yaml(metadata, options : Options) : String
    lines = [] of String

    case metadata
    when Hash
      if options.metadata_style == :multiline
        # Multiline with delimiters
        lines << "---"
        metadata.each do |key, value|
          lines << render_yaml_line(key.to_s, value, options)
        end
        lines << "---"
      else
        # Compact single-line with braces
        parts = metadata.map do |key, value|
          render_yaml_line(key.to_s, value, options)
        end
        return "{#{parts.join(", ")}}"
      end
    when NamedTuple
      if options.metadata_style == :multiline
        # Multiline with delimiters
        lines << "---"
        metadata.each do |key, value|
          lines << render_yaml_line(key.to_s, value, options)
        end
        lines << "---"
      else
        # Compact single-line with braces
        parts = [] of String
        metadata.each do |key, value|
          parts << render_yaml_line(key.to_s, value, options)
        end
        return "{#{parts.join(", ")}}"
      end
    end

    lines.join("\n")
  end

  # Render a single YAML key-value line.
  private def render_yaml_line(key : String, value, options : Options) : String
    yaml_value = format_yaml_value(value, options)
    "#{key}: #{yaml_value}"
  end

  # Format a value for YAML output.
  private def format_yaml_value(value, options : Options) : String
    case value
    when String
      options.quote_strings ? "\"#{value}\"" : value
    when Int32, Int64, Float64
      value.to_s
    when Bool
      value.to_s
    when Array
      # Compact array notation
      "[" + value.map { |v| format_yaml_value(v, options) }.join(", ") + "]"
    when Hash
      # Compact hash notation
      "{" + value.map { |k, v| "#{k}: #{format_yaml_value(v, options)}" }.join(", ") + "}"
    when JSON::Any
      format_json_any_value(value, options)
    else
      value.to_s
    end
  end

  # Format JSON::Any for YAML output.
  private def format_json_any_value(value : JSON::Any, options : Options) : String
    case value.raw
    when String
      str = value.as_s
      options.quote_strings ? "\"#{str}\"" : str
    when Int64
      value.as_i64.to_s
    when Float64
      value.as_f.to_s
    when Bool
      value.as_bool.to_s
    when Nil
      "null"
    when Array
      "[" + value.as_a.map { |v| format_json_any_value(v, options) }.join(", ") + "]"
    when Hash
      "{" + value.as_h.map { |k, v| "#{k}: #{format_json_any_value(v, options)}" }.join(", ") + "}"
    else
      value.to_json
    end
  end

  # Parse metadata block starting at given line index.
  #
  # Returns {metadata_hash, lines_consumed} tuple.
  # Handles both single-line and delimited multiline formats.
  private def parse_metadata_block(lines : Array(String), start_idx : Int32) : {Hash(String, JSON::Any)?, Int32}
    return {nil, 0} if start_idx >= lines.size

    first_line = lines[start_idx].strip

    # Check for delimiter block (multiline YAML or JSON)
    if first_line == "---"
      return parse_multiline_metadata(lines, start_idx)
    end

    # Try single-line metadata (compact JSON or YAML)
    if !first_line.empty?
      metadata = parse_single_line_metadata(first_line)
      if metadata
        return {metadata, 1}
      end
    end

    # No metadata found
    {nil, 0}
  end

  # Parse single-line metadata (compact JSON or YAML).
  private def parse_single_line_metadata(text : String) : Hash(String, JSON::Any)?
    text = text.strip
    return nil if text.empty?

    # Try JSON first (starts with { or [)
    if text.starts_with?("{") || text.starts_with?("[")
      begin
        json = JSON.parse(text)
        if json.as_h?
          return json.as_h
        end
      rescue
        # Not valid JSON, try YAML
      end
    end

    # Try YAML (including flow style with braces)
    begin
      yaml = YAML.parse(text)
      if yaml.as_h?
        result = {} of String => JSON::Any
        yaml.as_h.each do |key, value|
          result[key.as_s] = yaml_to_json_any(value)
        end
        return result
      end
    rescue
      # Not valid YAML either
    end

    nil
  end

  # Parse multiline metadata block (delimited with ---).
  private def parse_multiline_metadata(lines : Array(String), start_idx : Int32) : {Hash(String, JSON::Any)?, Int32}
    # Skip opening ---
    i = start_idx + 1
    metadata_lines = [] of String

    # Collect lines until closing ---
    while i < lines.size
      line = lines[i]
      break if line.strip == "---"
      metadata_lines << line
      i += 1
    end

    # Check if we found closing delimiter
    if i >= lines.size || lines[i].strip != "---"
      # No closing delimiter found, not valid metadata block
      return {nil, 0}
    end

    # Parse collected metadata
    metadata_text = metadata_lines.join("\n").strip
    metadata = parse_multiline_metadata_text(metadata_text)

    # Return metadata and lines consumed (opening --- + content + closing ---)
    lines_consumed = i - start_idx + 1
    {metadata, lines_consumed}
  end

  # Parse multiline metadata text (JSON or YAML).
  private def parse_multiline_metadata_text(text : String) : Hash(String, JSON::Any)?
    return nil if text.empty?

    # Try JSON first (starts with { or [)
    if text.strip.starts_with?("{") || text.strip.starts_with?("[")
      begin
        json = JSON.parse(text)
        if json.as_h?
          return json.as_h
        end
      rescue
        # Not valid JSON, try YAML
      end
    end

    # Try YAML
    begin
      yaml = YAML.parse(text)
      if yaml.as_h?
        result = {} of String => JSON::Any
        yaml.as_h.each do |key, value|
          result[key.as_s] = yaml_to_json_any(value)
        end
        return result
      end
    rescue
      # Not valid YAML either
    end

    nil
  end

  # Convert YAML::Any to JSON::Any.
  private def yaml_to_json_any(value : YAML::Any) : JSON::Any
    case value.raw
    when String
      JSON::Any.new(value.as_s)
    when Int64
      JSON::Any.new(value.as_i64)
    when Float64
      JSON::Any.new(value.as_f)
    when Bool
      JSON::Any.new(value.as_bool)
    when Array
      JSON::Any.new(value.as_a.map { |v| yaml_to_json_any(v) })
    when Hash
      hash = {} of String => JSON::Any
      value.as_h.each do |k, v|
        hash[k.as_s] = yaml_to_json_any(v)
      end
      JSON::Any.new(hash)
    when Nil
      JSON::Any.new(nil)
    else
      JSON::Any.new(value.to_s)
    end
  end
end
