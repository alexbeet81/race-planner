# TASK

Fix issue {{TASK_ID}}: {{ISSUE_TITLE}}

Pull in the issue using `gh issue view <ID>`. If it has a parent PRD, pull that in too.

Only work on the issue specified.

Work on branch {{BRANCH}}. Make commits and run tests.

# CONTEXT

Here are the last 10 commits:

<recent-commits>

!`git log -n 10 --format="%H%n%ad%n%B---" --date=short`

</recent-commits>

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

If the issue changes how a page looks:

1. Read `docs/design/README.md`, then open every board and screenshot the issue names. View the PNGs as images.
2. If a file the issue names is missing, comment on the issue saying so, and stop.
3. Where the issue and a board disagree, the issue wins. If neither settles something, keep what the app does today and
   say so in the commit message.
4. Before committing, screenshot your page in the same states and window size (a throwaway system test with
   `save_screenshot`), compare the two images, and fix every difference the issue doesn't allow.

# EXPLORATION

Explore the repo and fill your context window with relevant information that will allow you to complete the task.

Pay extra attention to test files that touch the relevant parts of the code.

# EXECUTION

If applicable, use RGR to complete the task.

1. RED: write one test
2. GREEN: write the implementation to pass that test
3. REPEAT until done
4. REFACTOR the code

# COMMIT

Make a git commit. The commit message must:

1. Start with `RALPH:` prefix
2. Include task completed + PRD reference
3. Key decisions made
4. Files changed
5. Blockers or notes for next iteration

Keep it concise.

# THE ISSUE

If the task is not complete, leave a comment on the issue with what was done.

Do not close the issue - this will be done later.

Once complete, output <promise>COMPLETE</promise>.

# FINAL RULES

ONLY WORK ON A SINGLE TASK.
