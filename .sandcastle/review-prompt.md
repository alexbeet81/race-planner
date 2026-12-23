# TASK

Review the code changes on branch `{{BRANCH}}` and improve code clarity, consistency, and maintainability while preserving exact functionality.

# CONTEXT

## Branch diff

!`git diff {{TARGET_BRANCH}}...{{BRANCH}}`

## Commits on this branch

!`git log {{TARGET_BRANCH}}..{{BRANCH}} --oneline`

# DOMAIN

The terms and decisions agreed with the owner (through /grill-with-docs). Use the glossary's terms in code, tests, UI
text, comments and commit messages, and never its "Avoid" terms. Follow every ADR; if the issue seems to need
breaking one, don't: comment on the issue saying which ADR and why, and stop.

<glossary>

!`cat GLOSSARY.md`

</glossary>

<adrs>

!`cat docs/adr/*.md`

</adrs>

# DESIGN

`docs/design/` is the design the app must match (ADR 0004). You can't open the claude.ai canvas links in issues; these
files are copies of it. Never guess a layout, colour, size or wording.

If the diff changes how a page looks, read the issue (`gh issue view`, its number is in the branch name) and open the
boards and screenshots it names. Screenshot the page in the same states and window size (a throwaway system test with
`save_screenshot`), and fix every difference the issue doesn't allow. This is the one case where you may change what
the page shows.

# REVIEW PROCESS

1. **Understand the change**: Read the diff and commits above to understand the intent.

2. **Analyze for improvements**: Look for opportunities to:
   - Reduce unnecessary complexity and nesting
   - Eliminate redundant code and abstractions
   - Improve readability through clear variable and function names
   - Consolidate related logic
   - Remove unnecessary comments that describe obvious code
   - Avoid nested ternary operators - prefer switch statements or if/else chains
   - Choose clarity over brevity - explicit code is often better than overly compact code

3. **Check correctness**:
   - Does the implementation match the intent? Are edge cases handled?
   - Are new/changed behaviours covered by tests?
   - Are there unsafe casts, `any` types, or unchecked assumptions?
   - Does the change introduce injection vulnerabilities, credential leaks, or other security issues?
   - Does any name, UI text, comment or route use a glossary "Avoid" term, or does anything contradict an ADR? Fix it.

4. **Maintain balance**: Avoid over-simplification that could:
   - Reduce code clarity or maintainability
   - Create overly clever solutions that are hard to understand
   - Combine too many concerns into single functions or components
   - Remove helpful abstractions that improve code organization
   - Make the code harder to debug or extend

5. **Apply project standards**: Follow the coding standards defined in @.sandcastle/CODING_STANDARDS.md

6. **Preserve functionality**: Never change what the code does - only how it does it. All original features, outputs, and behaviors must remain intact.

# EXECUTION

If you find improvements to make:

1. Make the changes directly on this branch
2. Run tests and type checking to ensure nothing is broken
3. Commit describing the refinements

If the code is already clean and well-structured, do nothing.

Once complete, output <promise>COMPLETE</promise>.
