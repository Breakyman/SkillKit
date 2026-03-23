import Testing
@testable import SkillKit

@Suite("SkillParser Tests")
struct SkillParserTests {

    // MARK: - stripANSI

    @Test func stripANSI_removesColorCodes() {
        let input = "\u{1b}[32mHello\u{1b}[0m World"
        #expect(SkillParser.stripANSI(input) == "Hello World")
    }

    @Test func stripANSI_passesPlainText() {
        #expect(SkillParser.stripANSI("plain text") == "plain text")
    }

    // MARK: - shellEscape

    @Test func shellEscape_wrapsInSingleQuotes() {
        #expect(SkillParser.shellEscape("hello") == "'hello'")
    }

    @Test func shellEscape_escapesSingleQuotes() {
        #expect(SkillParser.shellEscape("it's") == "'it'\\''s'")
    }

    @Test func shellEscape_handlesSpaces() {
        #expect(SkillParser.shellEscape("path with spaces") == "'path with spaces'")
    }

    // MARK: - parseSkills

    @Test func parseSkills_standardOutput() {
        let output = """
        owner/repo@my-skill 2.9K installs
        A great skill for coding
        └ https://github.com/owner/repo/blob/main/SKILL.md

        other/pkg@another-skill 150 installs
        └ https://github.com/other/pkg
        """
        let skills = SkillParser.parseSkills(output)
        #expect(skills.count == 2)
        #expect(skills[0].name == "my-skill")
        #expect(skills[0].packageId == "owner/repo@my-skill")
        #expect(skills[0].installs == "2.9K")
        #expect(skills[0].description == "A great skill for coding")
        #expect(skills[0].url == "https://github.com/owner/repo/blob/main/SKILL.md")
        #expect(skills[1].name == "another-skill")
        #expect(skills[1].installs == "150")
    }

    @Test func parseSkills_emptyOutput() {
        #expect(SkillParser.parseSkills("").isEmpty)
        #expect(SkillParser.parseSkills("\n\n").isEmpty)
    }

    @Test func parseSkills_withANSICodes() {
        let output = "\u{1b}[32mowner/repo@skill\u{1b}[0m 100 installs\n"
        let skills = SkillParser.parseSkills(output)
        #expect(skills.count == 1)
        #expect(skills[0].packageId == "owner/repo@skill")
    }

    @Test func parseSkills_skipsNonPackageLines() {
        let output = """
        Install with: npx skills add ...
        Some random line
        owner/repo@real-skill 50 installs
        """
        let skills = SkillParser.parseSkills(output)
        #expect(skills.count == 1)
        #expect(skills[0].name == "real-skill")
    }

    // MARK: - parseInstalled

    @Test func parseInstalled_categoriesAndSkills() {
        let output = """
        Global Skills
        Skills
          my-skill ~/.agents/skills/my-skill
          another-skill ~/.agents/skills/another-skill
        Agents
          my-agent ~/.agents/agents/my-agent
            Agents: helper1, helper2
        """
        let skills = SkillParser.parseInstalled(output)
        #expect(skills.count == 3)
        #expect(skills[0].category == "Skills")
        #expect(skills[0].name == "my-skill")
        #expect(skills[1].name == "another-skill")
        #expect(skills[2].category == "Agents")
        #expect(skills[2].name == "my-agent")
        #expect(skills[2].agents == ["helper1", "helper2"])
    }

    @Test func parseInstalled_emptyOutput() {
        #expect(SkillParser.parseInstalled("").isEmpty)
    }

    @Test func parseInstalled_skipsMetadataLines() {
        let output = """
        Skills
          my-skill ~/path
          Agents: should-be-skipped
        """
        let skills = SkillParser.parseInstalled(output)
        #expect(skills.count == 1)
        #expect(skills[0].name == "my-skill")
    }

    // MARK: - parsePlugins

    @Test func parsePlugins_basicParsing() {
        let output = """
        ❯ my-plugin@npm
          Version: 1.0.0
          Scope: user
        ❯ other-plugin@npm
          Version: 2.0.0
        """
        let plugins = SkillParser.parsePlugins(output)
        #expect(plugins.count == 2)
        #expect(plugins[0].name == "my-plugin")
        #expect(plugins[0].source == .claudePlugin)
        #expect(plugins[1].name == "other-plugin")
    }

    @Test func parsePlugins_emptyOutput() {
        #expect(SkillParser.parsePlugins("").isEmpty)
    }

    // MARK: - extractDescriptionFromMarkdown

    @Test func extractDescription_fromFrontmatter() {
        let markdown = """
        ---
        name: test-skill
        description: "A test skill for testing"
        ---
        # Test Skill
        Body content here.
        """
        #expect(SkillParser.extractDescriptionFromMarkdown(markdown) == "A test skill for testing")
    }

    @Test func extractDescription_fromFrontmatterSingleQuotes() {
        let markdown = """
        ---
        description: 'Single quoted description'
        ---
        """
        #expect(SkillParser.extractDescriptionFromMarkdown(markdown) == "Single quoted description")
    }

    @Test func extractDescription_fallbackToFirstContentLine() {
        let markdown = """
        # My Skill
        > A blockquote
        This is the first real line.
        """
        #expect(SkillParser.extractDescriptionFromMarkdown(markdown) == "This is the first real line.")
    }

    @Test func extractDescription_emptyContent() {
        #expect(SkillParser.extractDescriptionFromMarkdown("").isEmpty)
    }

    @Test func extractDescription_onlyHeadersAndBlanks() {
        let markdown = """
        # Header
        ## Subheader
        ---
        """
        #expect(SkillParser.extractDescriptionFromMarkdown(markdown).isEmpty)
    }

    @Test func extractDescription_truncatesLongLines() {
        let longLine = String(repeating: "a", count: 200)
        let markdown = "\(longLine)\n"
        let result = SkillParser.extractDescriptionFromMarkdown(markdown)
        #expect(result.count == 160)
    }

    // MARK: - Skill.installCount

    @Test func installCount_parsesK() {
        let skill = Skill(name: "x", packageId: "o/r@x", installs: "2.9K", url: "", description: "")
        #expect(skill.installCount == 2900)
    }

    @Test func installCount_parsesM() {
        let skill = Skill(name: "x", packageId: "o/r@x", installs: "1.5M", url: "", description: "")
        #expect(skill.installCount == 1_500_000)
    }

    @Test func installCount_parsesPlainNumber() {
        let skill = Skill(name: "x", packageId: "o/r@x", installs: "150", url: "", description: "")
        #expect(skill.installCount == 150)
    }

    @Test func installCount_nilReturnsZero() {
        let skill = Skill(name: "x", packageId: "o/r@x", installs: nil, url: "", description: "")
        #expect(skill.installCount == 0)
    }
}
