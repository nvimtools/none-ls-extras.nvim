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

    it("reports one input error even when the CLI also writes to stderr", function()
        assert.equals("json_raw", lintlang._opts.format)
        assert.same({ 0, 1 }, lintlang._opts.check_exit_code)
        local output = { { verdict = "ERROR", input_error = "Failed to parse", structural_findings = {} } }
        local errors = parser({ output = output, err = "Error: Input error: agent.json" })
        assert.same(parser({ output = output }), errors)
        assert.equals(1, #errors)
        assert.equals("input-error", errors[1].code)
        assert.equals(1, errors[1].severity)
        assert.equals(1, errors[1].row)
        assert.same({}, parser({ output = { { verdict = "PASS", input_error = vim.NIL } } }))
    end)

    it("distinguishes an unusable scan response from an input error", function()
        local errors = parser({ output = "not JSON", err = "failed to decode json" })
        assert.equals(1, #errors)
        assert.equals("scan-error", errors[1].code)
        assert.equals(1, errors[1].severity)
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
