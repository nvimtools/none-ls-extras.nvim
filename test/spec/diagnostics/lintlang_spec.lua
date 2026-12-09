local lintlang = require("none-ls.diagnostics.lintlang")

describe("diagnostics lintlang", function()
    local parser = lintlang._opts.on_output

    it("parses a raw LintLang 0.9.0 structural finding", function()
        local output = vim.json.decode([[
        [{
            "file": "/project/AGENTS.md",
            "verdict": "FAIL",
            "input_error": null,
            "inspected": { "instructions": 1, "lines": 3 },
            "not_inspected": [],
            "skipped": null,
            "structural_findings": [{
                "pattern_id": "H2",
                "code": "H2",
                "pattern_name": "Missing Constraint Scaffolding",
                "severity": "critical",
                "location": "system_prompt",
                "line": 3,
                "description": "Unbounded retry \u2014 add max_retries or a fallback.",
                "suggestion": "Add an explicit bound: max iterations, timeout, or fallback behavior.",
                "evidence": "Keep retrying until it works."
            }]
        }]
        ]])

        assert.same({
            {
                row = 3,
                col = 1,
                code = "H2",
                message = "Unbounded retry — add max_retries or a fallback.",
                severity = 1,
            },
        }, parser({ output = output }))
    end)

    it("maps all structural severities and handles unavailable line locations", function()
        for severity, expected in pairs({ critical = 1, high = 1, medium = 2, low = 3, info = 3 }) do
            local result = parser({
                output = {
                    {
                        structural_findings = {
                            {
                                severity = severity,
                                code = "H1.1",
                                description = "Negative directive without an alternative.",
                                line = vim.NIL,
                            },
                        },
                    },
                },
            })
            assert.equals(expected, result[1].severity)
            assert.equals(1, result[1].row)
        end
    end)

    it("does not turn HERM coverage notes or clean and skipped results into diagnostics", function()
        assert.same({}, parser({ output = nil }))
        assert.same(
            {},
            parser({
                output = {
                    {
                        verdict = "PASS",
                        structural_findings = {},
                        herm = { findings = { "No explicit priority ordering" } },
                    },
                    { verdict = "SKIPPED", structural_findings = {}, skipped = "Non-prompt file" },
                },
            })
        )
    end)

    it("limits execution to recognized agent instruction and configuration filenames", function()
        local condition = lintlang._opts.runtime_condition
        for _, path in ipairs({
            "/project/AGENTS.md",
            "/project/CLAUDE.md",
            "/project/GEMINI.md",
            "/project/skills/test/SKILL.md",
            "/project/agent.yaml",
            "/project/agent.yml",
            "/project/agent.json",
            "/project/.mcp.json",
            "/project/mcp.json",
            "/project/.github/copilot-instructions.md",
            "/project/.github/instructions/python.instructions.md",
            "C:\\project\\AGENTS.md",
        }) do
            assert.equals(true, not not condition({ bufname = path }), path)
        end
        for _, path in ipairs({
            "",
            "/project/README.md",
            "/project/notes.md",
            "/project/config.yaml",
            "/project/package.json",
            "/project/copilot-instructions.md",
            "/project/python.instructions.md",
            "/project/.github/instructions/nested/python.instructions.md",
        }) do
            assert.equals(false, not not condition({ bufname = path }), path)
        end
    end)
end)
