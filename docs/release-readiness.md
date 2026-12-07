# Android V1 release readiness

| Task | Local status | Validation or remaining gate |
| --- | --- | --- |
| A | Settings and Change Password reconstructed. Damaged bytes preserved. | Earlier edits in those files were unrecoverable |
| B | Auth gate, reminder service and screen reconcile account state | Synthetic scheduling tests and Android verification |
| C | Auth service and Change Password use a temporary verification session and account-bound update | Live security settings, email and session tests |
| D | Delete Account, Edge Function and guarded migration prepared | Schema verification and deployment approval |
| E–H | Privacy, legal drafts, About and Settings navigation implemented | Legal review and installed package metadata |
| I–J | Reviewed key data and auth paths and added focused regression cases | See batch report for command results. Live RLS remains open |
| K | Release configuration reviewed | Signing, device acceptance and publication |

## Prompt 011 local validation

The Prompt 011 Flutter regression suite passed 118 tests, and flutter analyze --no-pub reported no issues. The final focused Settings, profile and password run passed 12 tests. All six Edge Function tests passed with synthetic accounts and mocked endpoints. Git diff --check and a separate whitespace check of the new source files passed. The Android manifests and backup rules were parsed as XML. Live Supabase, Kotlin and native Android behavior require their own verification.

## Account deletion rollout requiring owner approval

1. In an isolated Supabase project, reconcile the existing migration ledger, including Gratitude. Run [verify-account-deletion.sql](database/verify-account-deletion.sql) and the read-only checks in the [database notes](database/security-and-migrations.md). Confirm validated cascade FKs into auth.users for profiles, journal entries, moods, meditation sessions, affirmation favorites and gratitude entries. Inventory additional ownership columns, indirect relationships, profile triggers, Storage buckets and external copies. Resolve discrepancies before applying the deletion migration.
2. Review and apply the deletion migration only in the approved test project. Confirm anon and authenticated roles lack direct RPC access and the service role has execute permission. Keep the service role credential in the Edge Function environment.
3. Deploy with supabase functions deploy delete-account --project-ref <approved-test-project>. Verify the gateway accepts the project's JWT format. The function verifies the bearer through Auth independently. A gateway configuration change requires separate approval.
4. Test with two disposable synthetic password accounts, each owning all six record types. Confirm unauthorized requests, wrong passwords, expired tokens and client-supplied target IDs leave both accounts intact. Confirm concurrent requests allow one verified deletion. Check the deleted account cannot sign in or refresh and its six sets of records are gone. Confirm the second account is unchanged. Test missing cascades and owned Storage objects as failure cases. Check what an already-issued bearer can do until expiry and complete direct two-account RLS checks for reads and writes.
5. Simulate dropped connections before and after commit and verify the UI reports an unconfirmed outcome. Check Auth gate transition, reminder cancellation, account-specific preference cleanup and absence of sensitive logs. The SQL transaction covers the hard delete and its database cascades. Backup, log and email retention require separate confirmation.
6. After production approval, repeat the reviewed migration and deployment in the approved project. Enable the client action using --dart-define=ACCOUNT_DELETION_ENABLED=true only after backend verification in the authorized build.

## Password verification

Confirm Secure password change and Require current password when changing password, email delivery and rate limits in the approved Supabase project. Test recent and older sessions, incorrect current passwords, expired and incorrect codes, weak and same-password rejection, expired sessions, network failures, and sign-out during a request. Verify recovery separately and confirm the shared client never adopts the temporary verification session. Check other-session behavior before making any revocation claim.

## Android and distribution

- Confirm distribution channel, Android application ID, publisher and signing. The Gradle release configuration uses debug signing. The ID is com.example.mindfulspace_app. Pubspec metadata is 1.0.0+1. Confirm the icon, version code and app label for release.
- After authorization, rebuild to include notification registration, Android receivers and the About metadata bridge. Prepare a signed APK for an approved direct-install channel or signed AAB for Play as applicable. Verify merged permissions, target SDK, final signing identity and current channel requirements. Confirm SharedPreferences session data does not transfer through Android backup or device migration.
- On the Samsung A31, test existing-session startup, fresh sign-in, scheduled-reminder sign-out, account switching and notification cold launch. On Android 13 or newer, test permission grant, denial and re-enabling from system settings. Check time changes, permission changes, reboot, time-zone changes and resume. Delivery uses Android inexact scheduling.
- Smoke-test authentication, recovery links, password changes, Settings, synthetic deletion and the core wellness flows in both themes. Check enlarged text, screen reader labels, narrow layouts, back, keyboard, offline and retry behavior. Verify About shows the installed package metadata.
- For Google Play, confirm public privacy policy, Data safety, any applicable health app declaration, and the external account deletion request URL. Verify the selected channel's publication requirements.

## Additional verification

Prompt 012 adds an owner-scoped journal request ID and a local uniqueness migration. Verify the migration and RLS before distributing the new client. Exercise a dropped-response retry with synthetic data and confirm one persisted row for the same request ID. Existing journal draft protection and confirmed deletion behavior are covered by local tests. Android build and device verification must also confirm package version retrieval and the new backup exclusions.

## Owner decisions

Confirm publisher identity and attribution, privacy and support contact, project email provider, hosting region, backup and operational retention, privacy request handling, and ownership of the external deletion process. Review terms, content rights, age eligibility if applicable, jurisdiction and limitations. Determine whether applicable obligations require data access or export. The app has no export facility. Approve the legal documents before publication.

## Git checkpoint

Review the diff and untracked files. With separate approval, stage only reviewed source, tests, migrations and documentation. Keep backups, archives, damaged-file copies and tooling cache out of the checkpoint. Agree how to record inherited work before committing. Tag the candidate after the live, device, legal and signing gates pass.
