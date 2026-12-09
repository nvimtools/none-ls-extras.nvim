local h = require("null-ls.helpers")
local methods = require("null-ls.methods")

local agent_files = {
    ["AGENTS.md"] = true,
    ["CLAUDE.md"] = true,
    ["GEMINI.md"] = true,
    ["SKILL.md"] = true,
    ["agent.yaml"] = true,
    ["agent.yml"] = true,
    ["agent.json"] = true,
    [".mcp.json"] = true,
    ["mcp.json"] = true,
}

return h.make_builtin({
    name = "lintlang",
    meta = {
        url = "https://github.com/hermes-labs-ai/lintlang",
        description = "Static authoring checks for agent instructions and tool configurations.",
        notes = {
            "Requires LintLang 0.9.0 or later. Install with `pip install lintlang`.",
            "Checks the saved file only, on open and save. Unsaved changes are not inspected.",
            "Limited to AGENTS.md, CLAUDE.md, GEMINI.md, SKILL.md, agent.yaml/yml/json, .mcp.json, mcp.json, .github/copilot-instructions.md, and .github/instructions/*.instructions.md.",
            "Reports structural findings at line granularity; missing locations use line 1. HERM coverage scores are not diagnostics. This is not a general prose linter or a runtime security check.",
        },
    },
    method = methods.internal.DIAGNOSTICS_ON_SAVE,
    filetypes = { "markdown", "yaml", "json" },
    generator_opts = {
        command = "lintlang",
        args = { "scan", "--format", "json", "--", "$FILENAME" },
        format = "json",
        runtime_condition = function(params)
            local path = params.bufname:gsub("\\", "/")
            return agent_files[vim.fn.fnamemodify(path, ":t")]
                or path:match("/%.github/copilot%-instructions%.md$") ~= nil
                or path:match("/%.github/instructions/[^/]+%.instructions%.md$") ~= nil
        end,
        on_output = function(params)
            local diagnostics = {}
            local severities = { critical = 1, high = 1, medium = 2, low = 3, info = 3 }
            for _, result in ipairs(params.output or {}) do
                for _, finding in ipairs(result.structural_findings or {}) do
                    table.insert(diagnostics, {
                        row = finding.line ~= vim.NIL and finding.line or 1,
                        col = 1,
                        code = finding.code,
                        message = finding.description,
                        severity = severities[finding.severity],
                    })
                end
            end
            return diagnostics
        end,
    },
    factory = h.generator_factory,
})
