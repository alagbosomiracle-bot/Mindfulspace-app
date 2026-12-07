# MindfulSpace Development Guidelines

## Product vision

MindfulSpace is a premium mental wellness application. It should feel calm, welcoming, safe, emotionally thoughtful and professionally designed. It must never resemble a generic student project.

## Development principles

- Preserve existing working functionality.
- Maintain the Flutter, Dart and Supabase technology stack.
- Preserve the existing screen, service, controller and widget architecture unless a change is explicitly approved.
- Reuse existing design tokens and reusable widgets.
- Maintain consistent light and dark mode support.
- Prioritize accessibility, reliability, privacy and maintainability.
- Do not introduce unnecessary dependencies or architectural complexity.
- Never display a successful save message unless the operation has succeeded.

## Security requirements

- Treat journal entries, mood records and wellness information as sensitive personal data.
- Never expose credentials, private user records or sensitive information in logs.
- Do not modify Supabase schemas, policies or database records without explicit authorization.
- Do not assume client-side user ID filtering replaces Row-Level Security.

## Implementation workflow

- Inspect relevant files before editing.
- Explain the proposed changes.
- Work on one approved task at a time.
- Preserve unrelated existing changes.
- Never discard, reset or overwrite existing user modifications without permission.
- Run targeted analysis and tests after implementation.
- Report changed files, test results, unresolved issues and potential risks.
- Wait for approval before moving to another task.
- Never automatically commit or push changes.

## Development environment

Project directory: `C:\Users\OMA\Desktop\mindfulspace_app`

Flutter executable: `C:\flutter\flutter\bin\flutter.bat`

- Use the full Flutter executable path when necessary.
- Prefer `flutter analyze --no-pub` for analysis when dependencies are already available.
- Do not upgrade Flutter, run `flutter clean`, install dependencies or rebuild the APK unnecessarily.

Physical device: Samsung A31, device ID `RF8N412MCTB`.

## Current development priority

### Release objective

Target a stable Android v1.0 release candidate by December 20, 2026. Freeze new feature development. Preserve the premium visual identity and existing working core wellness features: authentication, journal, mood tracking, meditation, dashboard and reflection history. Prioritize functional reliability, security, privacy and Android release readiness. Avoid unnecessary redesigns, refactoring and architectural changes.

Hide incomplete secondary features from user-facing navigation rather than expanding their scope. Defer the AI companion, community and group therapy to version 2.

### Issue priorities

- **Release blockers:** Any unresolved defect that risks sensitive-data exposure or cross-account access; unverified or ineffective Row-Level Security; core authentication or wellness flows that fail, lose data or report false success; release-signing/configuration failures; or missing required privacy and platform disclosures. Do not waive these to meet the date.
- **Important improvements:** Journal network-error feedback and unfinished-draft protection; reliable core-flow error/loading states; theme, accessibility and performance issues that materially affect use; hiding incomplete secondary features; and focused regression coverage.
- **Post-release enhancements:** AI companion, community, group therapy, expansion of incomplete secondary features, nonessential redesigns, broad refactors and other noncritical enhancements.

### 21-day release plan

1. **Days 1–2 (Nov 30–Dec 1) — Freeze and baseline:** Confirm v1 scope, inventory reachable features, reproduce core flows, record known issues, and establish targeted analyzer/test baselines. Do not start new features.
2. **Days 3–6 (Dec 2–5) — Batch A, Journal reliability:** Keep the verified deletion confirmation behavior; address journal network failures and draft-loss risks; verify save/delete concurrency and user feedback. Add focused tests for critical outcomes.
3. **Days 7–10 (Dec 6–9) — Batch B, security and privacy:** Read-only verify authentication/session handling, data access boundaries and Supabase RLS for all user data. Review logging, privacy disclosures, data retention and account/data handling. Any database changes require explicit authorization; do not proceed on assumptions.
4. **Days 11–13 (Dec 10–12) — Batch C, core regression:** Validate authentication, journal, mood, meditation, dashboard and reflection in light and dark themes, including failure states and accessibility basics. Fix only release-impacting defects.
5. **Days 14–15 (Dec 13–14) — Batch D, release scope/configuration:** Hide incomplete secondary features from navigation where approved; verify Android app identity, release configuration, permissions and required disclosures. Preserve existing core behavior.
6. **Days 16–18 (Dec 15–17) — Batch E, focused QA:** Run targeted static analysis and automated tests; test critical flows, network failures and account isolation without using real user records. Resolve blockers and record important residual risks.
7. **Days 19–20 (Dec 18–19) — Release-candidate verification:** Build the Android release candidate only after blockers pass; install and smoke-test on the Samsung A31 and verify release configuration. Avoid unrelated rebuilds.
8. **Day 21 (Dec 20) — Go/no-go:** Review test evidence, privacy/security findings and known issues. Produce the v1.0 RC only if no release blockers remain; otherwise defer the RC rather than compromise security, privacy or essential functionality.

Work in one approved batch at a time. Obtain explicit approval before implementation, database changes, commits or pushes, and before moving to another task. Prefer targeted analysis and automated tests to reduce unnecessary rebuilds. Classify newly discovered issues as release blockers, important improvements or post-release enhancements and keep the release scope limited to this plan.
