# Project instructions

Respond to the user in Arabic, including progress updates and final reports.
Keep technical identifiers, commands, filenames and code in their original form.
Follow the project's existing conventions. Inspect the
nearest applicable instructions, manifests, docs and current changes before
editing. Preserve unrelated work and private data. Ask only when a missing
decision blocks safe progress. Do not import policies from other projects.

Start with a narrow path or symbol search. For docs try
`python3 .agents/bin/lookup.py TERM`. Read surrounding source before acting.
Reuse fresh evidence, batch independent reads, skip caches and generated files.
Keep responses concise. For noisy noninteractive checks use
`python3 .agents/bin/brief.py COMMAND ARGS...`. Diagnose failures before retrying.
Run focused checks then applicable project gates. Report executed checks,
limitations and unresolved risks. Never weaken verification to save tokens.

Load relevant rules in `.agents/rules/` and workflows in `.agents/skills/`
only when needed. Names, documentation, storage, Flutter, versions and Git
are conditional on the project and task. Follow the project's authorization
for commits, pushes, releases and destructive operations. Never expose secrets.
Keep optional usage diagnostics local. No telemetry, background polling or
automatic release publication. Treat any reference examples as inactive.

For ExaHub, consult `project-docs/overview.md`, `project-docs/plan.md`, and
`project-docs/sprints.md` when present and relevant; otherwise use the current
code and available project records. Verify proposed behavior against the
current code, since planning documents may differ. The Flutter manifest is
`pubspec.yaml`; do not bump its version merely for a commit. When a commit is
authorized, prefix its subject with `0.days.prompts:`, as defined in
`.agents/rules/git-workflow.md`, and commit only the intended changes.

After every completed ExaHub update, run the applicable checks, commit the
intended changes, and immediately push the commit to the working branch on
GitHub. This is standing authorization. Verify the remote tip after each push.
Also, when an Android device is connected, immediately build the `android-arm64`
release APK and install it with `adb install -r` without asking again.
