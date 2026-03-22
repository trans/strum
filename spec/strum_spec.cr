require "./spec_helper"

describe Strum do
  describe "VERSION" do
    it "has a version" do
      Strum::VERSION.should eq("0.1.0")
    end
  end

  describe ".to_markdown" do
    it "converts sections with multiline YAML metadata (default)" do
      sections = [
        {
          "id"       => "test-section",
          "title"    => "Test Section",
          "metadata" => {"kind" => "design", "status" => "proposed"},
          "content"  => "This is the content."
        }
      ]

      markdown = Strum.to_markdown(sections)

      markdown.should contain("## [test-section] Test Section")
      markdown.should contain("---")
      markdown.should contain("kind: \"design\"")
      markdown.should contain("status: \"proposed\"")
      markdown.should contain("---")
      markdown.should contain("This is the content.")
    end

    it "converts sections with compact YAML metadata (single-line)" do
      sections = [
        {
          "id"       => "test-section",
          "title"    => "Test Section",
          "metadata" => {"kind" => "design", "status" => "proposed"},
          "content"  => "This is the content."
        }
      ]

      options = Strum::Options.new(
        metadata_format: :yaml,
        metadata_style: :compact,
        quote_strings: false
      )
      markdown = Strum.to_markdown(sections, options)

      markdown.should contain("## [test-section] Test Section")
      markdown.should contain("kind: design, status: proposed")
      markdown.should_not contain("---")
      markdown.should contain("This is the content.")
    end

    it "converts sections with compact JSON metadata" do
      sections = [
        {
          "id"       => "test-section",
          "title"    => "Test Section",
          "metadata" => {"kind" => "design", "status" => "proposed"},
          "content"  => "This is the content."
        }
      ]

      options = Strum::Options.new(metadata_format: :json, metadata_style: :compact)
      markdown = Strum.to_markdown(sections, options)

      markdown.should contain("## [test-section] Test Section")
      markdown.should contain("{\"kind\":\"design\",\"status\":\"proposed\"}")
      markdown.should_not contain("---")
      markdown.should contain("This is the content.")
    end

    it "works with NamedTuples" do
      sections = [
        {
          id:       "test",
          title:    "Test",
          metadata: {kind: "design", status: "accepted"},
          content:  "Design content."
        }
      ]

      markdown = Strum.to_markdown(sections)

      markdown.should contain("## [test] Test")
      markdown.should contain("kind: \"design\"")
      markdown.should contain("status: \"accepted\"")
      markdown.should contain("Design content.")
    end

    it "handles multiple sections" do
      sections = [
        {
          "id"       => "auth",
          "title"    => "Authentication",
          "metadata" => {"kind" => "design"},
          "content"  => "Auth work"
        },
        {
          "id"       => "database",
          "title"    => "Database",
          "metadata" => {"kind" => "design"},
          "content"  => "DB work"
        }
      ]

      markdown = Strum.to_markdown(sections)

      markdown.should contain("## [auth] Authentication")
      markdown.should contain("## [database] Database")
    end

    it "handles different heading levels" do
      sections = [
        {
          "id"       => "top",
          "title"    => "Top Level",
          "level"    => 1,
          "metadata" => {"kind" => "project"},
          "content"  => "Project description"
        },
        {
          "id"       => "subsection",
          "title"    => "Subsection",
          "level"    => 3,
          "metadata" => {"kind" => "design"},
          "content"  => "Design details"
        }
      ]

      markdown = Strum.to_markdown(sections)

      markdown.should contain("# [top] Top Level")
      markdown.should contain("### [subsection] Subsection")
    end

    it "handles sections without metadata" do
      sections = [
        {
          "id"      => "simple",
          "title"   => "Simple Section",
          "content" => "Just content, no metadata."
        }
      ]

      markdown = Strum.to_markdown(sections)

      markdown.should contain("## [simple] Simple Section")
      markdown.should_not contain("---")
      markdown.should_not contain("kind:")
      markdown.should contain("Just content, no metadata.")
    end

    it "handles sections without content" do
      sections = [
        {
          "id"       => "empty",
          "title"    => "Empty Section",
          "metadata" => {"kind" => "design"}
        }
      ]

      markdown = Strum.to_markdown(sections)

      markdown.should contain("## [empty] Empty Section")
      markdown.should contain("kind: \"design\"")
    end

    it "handles YAML without quoted strings when configured" do
      sections = [
        {
          "id"       => "test",
          "title"    => "Test",
          "metadata" => {"kind" => "design", "status" => "proposed"}
        }
      ]

      options = Strum::Options.new(
        metadata_format: :yaml,
        metadata_style: :multiline,
        quote_strings: false
      )
      markdown = Strum.to_markdown(sections, options)

      markdown.should contain("kind: design")
      markdown.should contain("status: proposed")
      markdown.should_not contain("\"design\"")
    end

    it "supports compact YAML with braces" do
      sections = [
        {
          "id"       => "test",
          "title"    => "Test",
          "metadata" => {"kind" => "design", "status" => "proposed"}
        }
      ]

      options = Strum::Options.new(
        metadata_format: :yaml,
        metadata_style: :compact,
        quote_strings: false
      )
      markdown = Strum.to_markdown(sections, options)

      markdown.should contain("## [test] Test")
      markdown.should contain("{kind: design, status: proposed}")
      markdown.should_not contain("---")
    end

    it "supports multiline JSON with delimiters" do
      sections = [
        {
          "id"       => "test",
          "title"    => "Test",
          "metadata" => {"kind" => "design", "status" => "proposed"}
        }
      ]

      options = Strum::Options.new(
        metadata_format: :json,
        metadata_style: :multiline
      )
      markdown = Strum.to_markdown(sections, options)

      markdown.should contain("## [test] Test")
      markdown.should contain("---")
      markdown.should contain("\"kind\": \"design\"")
      markdown.should contain("\"status\": \"proposed\"")
    end
  end

  describe ".parse" do
    it "parses compact JSON metadata" do
      markdown = <<-MD
      ## [test-section] Test Section
      {"kind": "design", "status": "proposed"}

      This is the content.
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(1)
      sections[0]["id"].should eq("test-section")
      sections[0]["title"].should eq("Test Section")
      sections[0]["level"].should eq(2)
      sections[0]["metadata"].should eq({"kind" => "design", "status" => "proposed"})
      sections[0]["content"].should eq("This is the content.")
    end

    it "parses compact YAML metadata with braces" do
      markdown = <<-MD
      ## [test-section] Test Section
      {kind: design, status: proposed}

      This is the content.
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(1)
      sections[0]["id"].should eq("test-section")
      sections[0]["title"].should eq("Test Section")
      sections[0]["metadata"].should eq({"kind" => "design", "status" => "proposed"})
    end

    it "parses multiline YAML metadata with delimiters" do
      markdown = <<-MD
      ## [test-section] Test Section
      ---
      kind: design
      status: proposed
      ---

      This is the content.
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(1)
      sections[0]["id"].should eq("test-section")
      sections[0]["metadata"].should eq({"kind" => "design", "status" => "proposed"})
      sections[0]["content"].should eq("This is the content.")
    end

    it "parses multiline JSON metadata with delimiters" do
      markdown = <<-MD
      ## [test-section] Test Section
      ---
      {
        "kind": "design",
        "status": "proposed"
      }
      ---

      This is the content.
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(1)
      sections[0]["metadata"].should eq({"kind" => "design", "status" => "proposed"})
      sections[0]["content"].should eq("This is the content.")
    end

    it "parses sections without metadata" do
      markdown = <<-MD
      ## [simple] Simple Section

      Just content, no metadata.
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(1)
      sections[0]["id"].should eq("simple")
      sections[0]["title"].should eq("Simple Section")
      sections[0]["metadata"]?.should be_nil
      sections[0]["content"].should eq("Just content, no metadata.")
    end

    it "parses sections without content" do
      markdown = <<-MD
      ## [empty] Empty Section
      {"kind": "design"}
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(1)
      sections[0]["id"].should eq("empty")
      sections[0]["metadata"].should eq({"kind" => "design"})
      sections[0]["content"]?.should be_nil
    end

    it "parses multiple sections" do
      markdown = <<-MD
      ## [auth] Authentication
      {"kind": "design"}

      Auth work

      ## [database] Database
      {kind: design}

      DB work
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(2)
      sections[0]["id"].should eq("auth")
      sections[0]["title"].should eq("Authentication")
      sections[1]["id"].should eq("database")
      sections[1]["title"].should eq("Database")
    end

    it "parses different heading levels" do
      markdown = <<-MD
      # [top] Top Level
      {"kind": "project"}

      Project description

      ### [subsection] Subsection
      {"kind": "design"}

      Design details
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(2)
      sections[0]["level"].should eq(1)
      sections[1]["level"].should eq(3)
    end

    it "handles YAML arrays and nested structures" do
      markdown = <<-MD
      ## [config] Configuration
      ---
      kind: design
      tags: [important, security]
      settings:
        timeout: 30
        retry: true
      ---

      Configuration details.
      MD

      sections = Strum.parse(markdown)

      sections.size.should eq(1)
      metadata = sections[0]["metadata"].as_h
      metadata["kind"].as_s.should eq("design")
      metadata["tags"].as_a.map(&.as_s).should eq(["important", "security"])
      settings = metadata["settings"].as_h
      settings["timeout"].as_i.should eq(30)
      settings["retry"].as_bool.should eq(true)
    end
  end
end
