Approved Inbox initial bank-balance acceptance and recovery (2026-12-13): An active reconciliation alone must not block safe first acceptance in ordinary or paired SMS confirmation. Use a dedicated initial path inside the caller's fresh-writer-admitted atomic transaction; reject any existing original or review history, including legacy revision-zero evidence. The effective accepted report time and original source time when known must be strictly after every active boundary. Preserve the independent before/equal-boundary ledger guard and conservative subsequent historical-review guard; moving old source evidence forward is not an exemption. Retain immutable originals and the existing revisioned review/backup representation. On true dependency errors, offer the existing conservative account-wide recovery preview and separate confirmation inline from the retained Inbox form. Cancellation writes nothing; pending recovery blocks duplicates and dismissal; stale consent requires a new preview. Preserve drafts and require explicit SMS confirmation retry after recovery, never automatic reversal or resave. Commit and refresh remain separate. No device repair/installation, parser, schema or dependency change is authorized. Same-schema older writers remain unapproved. See docs/verification/BANK_CONFIRMATION_ACCEPTANCE.md for local evidence and independent/device/restore gates.

Approved calendar-note cards and deletion (2026-12-13): Supersedes the older no-note-deletion rule for this feature only. Today/upcoming and Calendar Month/Week reuse commitment card layout, framed note identity colors, Jalali date and full description. Body is inert; explicit pencil Edit opens the existing guarded sheet and trash Delete requires confirmation. Retain revisioned heads/history and terminal tombstones under fresh SQLite writer admission; remove only disposable day indexes. Reject stale edits and resurrection, strictly validate legacy/new metadata and backup chains, and preserve cold reopen. Cancellation writes nothing; pending commands block exit/duplicates. Commit and refresh are separate; retry reading without resaving. Search keeps its existing navigation and excludes deleted notes. Preserve coherent Today snapshots, Calendar visibility independence, no annual recurrence and no occurrence/attention/finance/entitlement/reminder effects. No schema or dependency change; same-schema older writers are not approved. See docs/CALENDAR_NOTES_VERIFICATION.md for acceptance and open device/full-UI-restore/independent gates.

Approved personal occasions and dated notes in Today (2026-12-12): Global Add offers independent personal occasions (birthday, wedding, acquaintance, death anniversary, other) with explicit Jalali month/day, visible annual default, optional original year for annual occasions and required year for one-off occasions. Retain revisioned heads/history and deletion tombstones under fresh SQLite writer admission and strict personal-backup validation. Annual Esfand 30 clamps in nonleap years without changing its anchor. Month/Week have an independent default-on occasion visibility choice; existing single-date notes remain independent. Both types join the coherent gated root Today snapshot at startup, resume and local-day changes, regardless of Calendar visibility. Reuse the occurrence section predicate: same civil day is Today; otherwise require a future date within the exact seven-day duration, with civil midnight used only for comparison, never persisted or presented as an event time. Retain the shared upcoming cap/order, show a Jalali date and type icon, and open the existing note editor. Approved occasion-card refinement: Today/upcoming and Calendar Month/Week reuse one commitment-style card with a theme-colored framed type icon, projected date, recurrence/type, original anchor/year and full description. The body does not navigate; explicit pencil Edit opens the existing guarded bottom sheet and trash Delete requires confirmation of the whole occasion including annual recurrence. Preserve revision guards, no-write cancellation and refresh-only retry after commit. Refresh after committed edits/deletion; refresh failure retries reading without resaving. Neither type creates occurrence, attention, overdue, progress, finance, entitlement or reminder effects. The native Today widget remains occurrence-only with unchanged attention count. Notes gain neither annual recurrence nor deletion. No schema or dependency change; same-schema older-writer compatibility is not established. See docs/verification/PERSONAL_OCCASIONS_VERIFICATION.md; real-device, full UI restore and independent release acceptance remain open.

Approved seasonal Android launcher (2026-12-08; optical sizing refinement 2026-12-20): More > Settings offers a default-on seasonal launcher preference on Android only; hide it on unsupported platforms. Use civil-date windows beginning two days before each occasion and ending inclusively: Nowruz through Farvardin 13, Yalda on Azar 30, Christmas on December 25 and Valentine's Day on February 14. Preserve deterministic overlap priority Nowruz, Yalda, Christmas, Valentine's Day; disabled/outside-window/expired-cache selection uses the original icon. Keep strict versioned boolean metadata, explicit saved off, cold-reopen and backup validation; missing metadata means on, malformed known metadata is rejected. Save durably before publishing or calling native code. Retain the prior effective value and retry draft on save failure; report native application failure separately after a successful save, and retry native application without resaving. Renew the disposable native date-window cache at startup, resume and local-day changes; the horizon is the previous Gregorian year through current year + 5, not indefinite scheduling. Keep the original icon until initial durable sync. Use five aliases targeting the still-enabled explicit MainActivity: API 33+ batch updates, older APIs sequential enable-first updates, without killing the app. Older launchers may briefly show duplicate icons; cache and OS delays preclude exact-time guarantees. Reconcile through inexact next-local-midnight scheduling and date/time/timezone/boot/package-replacement broadcasts, without a seasonal service or exact-alarm permission requirement. Preserve original artwork and the reproducible resource generator. Fit adaptive artwork for optical parity of the central PlanAct mark with the original icon; controlled trimming of peripheral decoration by launcher masks is allowed, but the central mark must remain intact and prominent. Preserve existing explicit notification/widget intents. No personal-domain, schema or application dependency change. The durable choice is recorded here and in the [PRD](docs/product/PRD.md) and [verification record](docs/verification/SEASONAL_LAUNCHER_VERIFICATION.md); no new ADR is required. Delivered implementation and local evidence are not release acceptance: real-device launcher/upgrade/restore and independent review remain open; the root replacement-generation test is not a full encrypted restore journey.

Approved manual SMS transfer proposals (2026-12-29): Supersedes resolved-only manual exclusion and candidate-dependent action visibility. Show the manual action for every eligible unconfirmed incoming/outgoing SMS, including zero matches with actionable localized guidance. Only explicitly unresolved currency evidence may receive a visible transient preference proposal; preserve known/reviewed units and never infer missing legacy metadata. Pin the preference across picker and review. All manual consumers share distinct-source, eligible opposite-direction, equal positive canonical integer IRR admission; do not impose automatic time/account constraints. Automatic matching remains unchanged. Return original suggestions from selection and retain original expected snapshots for fresh writer admission. Require explicit distinct account choices without preselection and atomic final confirmation. Preserve receipt proposals, drafts, retry/recovery, immutable evidence and commit-versus-refresh separation. No parser, schema, dependency or version change. See docs/verification/INBOX_PRESENTATION_CONSISTENCY_VERIFICATION.md.

Approved bank comparison scopes 1–3 (2026-12-08): Preserve Inbox's visible independent balance unit/time proposals and atomic final acceptance, immutable extraction and actual-source-time distinction. Finance offers an explicit per-account new comparison period through preview and confirmation. Append audited revisioned metadata only; retain every original, review, reconciliation and ledger effect. Capture existing observation/Inbox/source identities and the account's greatest known actual report time; existing identities, replay and known older/equal reports never enter the new period. New incomplete evidence still blocks. Never use reset/open/confirmation/receipt time as report time. Admit the SQLite writer before re-reading the expected preview token and appending the boundary. Preserve historical reconciliation/backdated-write recovery guards independently of period membership; reset never reverses money. Comparison browsing remains available for zero, incomplete, reconciled and missing reports, while financial commands remain separately guarded. Label excluded historical evidence and distinguish ledger-at-report from current ledger, never imply live bank access. Strictly validate and preserve period metadata in backups. No schema or dependency change; same-schema older writers do not understand this boundary and are not approved for downgrade/writing without separate compatibility acceptance. See docs/BANK_BALANCE_VERIFICATION.md and docs/verification/BANK_CONFIRMATION_ACCEPTANCE.md; local tests are not independent/device release acceptance.

Approved background gallery (2026-12-07): Missing background metadata defaults to Persian Waves; preserve every saved choice including explicit none, and retain the unknown-key none fallback without rewriting metadata. Offer seven bundled offline images plus none in a responsive wrapping selector with readable scalable labels and standard targets. Reuse durable save-before-publish, failure/retry, root overlays and backup metadata semantics; no schema or dependency change. See docs/verification/BACKGROUND_GALLERY_VERIFICATION.md.

Approved Today widget card refinement (2026-12-06): Supersedes the simple-row presentation below only. Use rounded schedule/attention cards and distinct inset occurrence surfaces; retain native scalable text. Match the actual root FAB primaryContainer/onPrimaryContainer pair and shared card radius, including Android 11 via geometry-only images rather than rectangular color replacement. Preserve resize minimum 140dp, initial 240dp/4x3, coherent refresh, privacy, navigation and disposable-cache semantics; no SQL, schema or dependency change.

Approved Android Today widget (2026-12-06): Publish at most three nonfinancial Today occurrence rows and the exact centralized attention count from the existing coherent gated root refresh, never parallel widget SQL. Treat snapshots as disposable device-local caches, not backup data. Hide rows whenever app lock is enabled or its setting is unresolved; clear native titles before persisting lock enablement and publish public rows only after successful durable disabling. Defer cold/warm navigation until lock readiness/unlock, re-resolve durable commitment IDs and reuse existing Details/Quick Add. Invalidate and retire publication before exclusive backup/export/restore boundaries; reject old-generation completions. Refresh on existing commands, startup/resume and local day changes; no background completeness claim, dependency or schema change. The approved readable redesign supersedes glass styling: emphasize the Jalali day with month/weekday and optional year, keep one quick-add at logical end, one schedule card with simple rows and a smaller attention card (warm only above zero). Use nearly opaque tonal shared palette roles and native scalable text, reducing rows instead of shrinking fonts. Defer hints while a pushed/modal route overlays root and resume after natural return, never force-pop drafts; attention targets the actual Today attention section. See docs/verification/TODAY_WIDGET_VERIFICATION.md for evidence and open native/independent acceptance.

Approved top-bar Inbox access (2026-12-06): Keep Inbox at logical end after Search in the root app bar (left of Search in Persian RTL), retaining existing entry points. Show the existing pending/edited suggestion count, hide zero, cap visual counts at localized 99+ and expose the exact count accessibly. Opening never clears review state. Reuse existing durable loading and command/SMS refresh paths and shared attention colors; no extra reads, permissions, notification behavior, schema or dependencies. See docs/verification/INBOX_PRESENTATION_CONSISTENCY_VERIFICATION.md.

Approved monthly grouped horizontal chart (2026-12-06): Reports overview/cash flow uses the same grouped horizontal income/expense bars at every width, with Jalali month/year groups, legend above and exact current-unit amounts. The approved visual refinement uses one shared plot per currency, a fixed month-label column, continuous zero/grid lines and exact labels beside bar endpoints with safe space for signed, zero and long amounts. Remove independent track backgrounds and repeated direction labels; retain direction text in the shared legend and accessible row semantics. Include only months containing eligible movement records, including zero-net months; missing directions show zero. Preserve signed reversals on their own dates, refunds, exact allocation shares, currencies, filters and coherent snapshot refresh. Use existing green incoming and warm attention outgoing roles with textual labels. No internal scrolling; grow naturally within ordinary page scrolling. Other charts and persistence remain unchanged; no schema or dependency change. See docs/verification/REPORTS_PRESENTATION_VERIFICATION.md.

Approved bank history secondary navigation (2026-12-05): Keep bank report history in the account secondary menu, not a main-card action/list. Reveal source-time-descending history in explicit batches of 20 with lazy rows; unknown source times follow known times without inference. Preserve existing evidence editing, dependency recovery and card/history refresh; browsing/cancellation writes nothing. This presentation bound is not database pagination and adds no schema or dependency.

Approved SMS transfer review simplification (2026-12-05): Inbox own-account transfer review keeps all edits local until final atomic confirmation. Populate each SMS amount/unit/date/time; preserve extracted components and reviewer overrides, fill only missing date/time components from that SMS received timestamp, never current/import/open time. Pin the app default only for unknown units and show concise receipt/default provenance. Require explicit source/destination account selection without preselection. Final transfer confirmation accepts displayed proposals without another acknowledgement or independently saved edit. Opening/cancellation write nothing; retry retains drafts, stale state requires explicit refresh/review. Preserve original evidence, revisions, writer admission, exact equal amounts without inferred fees, independent balances, grouping/refresh/Undo and strict actual-source-time automatic pairing. No schema, dependency or backup-format change. See docs/verification/SMS_TRANSFER_PAIRING_VERIFICATION.md.

Approved ordinary completion recording simplification (2026-12-05): In the occurrence action path, Save in the optional-note form for completed/attended directly invokes the existing atomic result command without a second confirmation. Preserve pending-command dismissal/duplicate protection, draft retention and retry, refresh, feedback and existing Undo. Keep confirmations for other outcomes and text-evidence authoring/discard unchanged. No domain, schema, backup-format or dependency change. See docs/SCHEDULE_ACTUAL_VERIFICATION.md.

Approved optional cloud-backup scope (2026-12-02; design finalized, not implemented): The first cloud version supports both Google Drive and OneDrive, explicit opt-in scheduled encrypted backups and user-selected guided restore, not synchronization or unattended database replacement. Generate a dedicated random cloud recovery key, require separate-safe-storage acknowledgement, retain it only in OS secure storage for scheduled encryption and allow protected retrieval while it exists in that installation. Do not put cloud keys or OAuth credentials in manual/cloud payloads or logs. This is a separate cloud-only key-retention contract: preserve manual format 1/2 compatibility and the fresh independent, unpersisted key per manual export under ADR 0018. Reuse validated snapshot/restore safety boundaries without bypassing strict schema/writer guards; coordinate UI, background workers, SMS and native alarms across snapshot/replacement, and never hold exclusive application admission throughout network transfer. Restore must not reactivate source-device cloud consent, credentials or schedules. Disconnection/stopping must not implicitly delete keys or remote backups. ADR 0027 finalizes Android-only personal accounts, one connected account per provider but one active sending destination, explicit initially-unselected daily/weekly scheduling, visible unmetered-network default and seven successful backups per independent collection. Use the independent cloud v1 HKDF-SHA256/AES-256-GCM envelope with the complete header authenticated, full remote re-download length/SHA-256 verification, official native provider SDK bridges and AndroidX WorkManager. Require a secure device lock, Keystore-protected credential storage available only after first device unlock, and fresh device authentication separately for key reveal and copy. No in-app cloud-key deletion/rotation or delete-all remote command ships in v1. Keep cloud operational SQLite state outside portable personal backups; coordinate all database runtimes through shared/exclusive native OS file locks and durable generation/ownership checks. Manual or cloud restore invalidates cloud jobs and pauses sending; explicit resumption creates a new collection. See docs/adr/0027-scheduled-cloud-backup.md, docs/CLOUD_BACKUP_DEVELOPMENT.md and PRD section 20 for exact limits, budgets and behavior. No design decision remains deferred before development; actual provider provisioning, native/security tests and independent acceptance remain execution/release gates. This documentation adds no dependency, migration, implementation or release acceptance; existing backup/device/independent gates remain open.

Approved direct-tag amount reports (2026-12-01, latest): Supersedes primary-tag and combination-set donuts below for expense/income reports. Use existing direct stable-ID memberships as overlapping independent horizontal amount bars, never require primary-tag selection in ordinary forms. Show five positive named groups by exact amount descending, stable-ID ascending ties; list remaining groups individually in a counted expandable section, never summed Other. Keep truly untagged separate outside the cap and retain zero/negative groups. Display unique movement total separately, no share percentages, and disclose overlapping rows are not additive. Preserve currencies, filters, exact allocation-only amounts and original memberships for reversals on their own dates including originals outside range. Reuse coherent snapshots; no new reads, schema or dependencies. Preserve retained primary heads/history, schema 22 migration/writer guards and strict backup/correction safeguards; ordinary UI retirement is not data deletion. See docs/REPORTS_VERIFICATION.md for fresh evidence and open independent/device gates.

Approved primary report tag (2026-12-01, latest; recorded after delegated storage/authoring implementation): Explicitly supersedes tag-combination categorization below for both expense and income-source donuts. Each income/expense may have ONE explicitly chosen existing direct stable-ID tag as its primary report tag, or an explicitly cleared/absent designation. Never infer from membership order, legacy category or commitment tags; preserve all supplemental memberships. Read primary IDs in bulk inside the existing coherent report snapshot; reversals use the original entry's primary on their own dates, including originals outside the selected range. Preserve exact allocation-only amounts, currencies, filters, positive-total percentages and zero/negative disclosure. Delegated storage uses schema 22: retain migration, cold-restart, strict backup and previous-writer rejection safeguards; a version number alone is not writer safety. This reader/domain integration adds no migration or dependency and does not authorize rewriting legacy data. Chart integration is implemented for both donuts: rank positive named primary groups by exact integer amount descending with stable-ID ascending ties; show ten plus a disjoint Other of remaining positive named groups. Keep the missing-primary group separately outside that cap, never inside Other; retain every exact nonpositive group and full Other-member details with positive-total percentages. Bulk primary-tag authoring is NOT implemented and needs a major route change; the overall capability remains PARTIAL and not release-ready pending bulk scope and independent/device acceptance. See docs/REPORTS_VERIFICATION.md.

Superseded report tag-combination categorization (2026-12-01): Both expense and income-source donuts in Reports overview/cash flow use durable direct transaction tag memberships from the existing coherent snapshot, not the legacy category column. Each distinct stable-ID set is one disjoint group regardless of membership order; count each movement once, retain an explicit untagged group and never split money between tags. Reversals use original-entry tags on their own dates; retain filtered allocation-only amounts without inferring commitment tag inheritance. Percentages describe positive group totals, not net cash; preserve exact zero/negative details and disclosure. No extra reads, writes, schema, dependencies or legacy-data rewriting. Existing category detail grouping/filter compatibility remains out of scope. See docs/REPORTS_VERIFICATION.md.

Approved month-position analysis and responsive charts (2026-11-30, latest): Supersedes all prior week-of-month majority-week and four-observed-day rules. Keep the internal weekOfMonth identifier for compatibility, but present four month-position periods (days 1-7, 8-14, 15-21, 22-month end), labelled Persian بازهٔ ماه. Include every observed past day through yesterday and all eligible movements, including clipped/partial periods; disclose observed day and partial-period counts. Preserve exact rational daily-average ranking, totals and weighted other-day baselines. Fit/wrap chart categories at actual width/text scale; use readable vertical-flow bar fallback for dense columns rather than horizontal scrolling, shrinking text or hiding exact values. Preserve RTL, themes, accessible details and compact annual heatmap. No new reads, writes, schema or dependencies. See docs/verification/REPORTS_PRESENTATION_VERIFICATION.md.

Approved report readability revision (2026-11-30): Supersedes earlier heatmap scrolling/day-target and clipped-week requirements. Render the full annual heatmap as compact noninteractive cells fitting available width, without cell numbers; retain truthful date/state semantics and standard-target expandable daily details. Label chart axes and categories directly, preserving exact values. Week-of-month includes Saturday-Friday periods with at least four days in the same month and at least four observed days in the selected past range; number eligible natural weeks consecutively and exclude rejected samples from that dimension only, including its weighted baseline. No new reads, writes, schema or dependencies.

Approved annual transaction heatmap (2026-11-30): Reports starts with a GitHub-like full Jalali year grid (Saturday-first weekday rows, week columns, month labels and intensity legend), before controls. Default report range is the current Jalali year, with an explicit current-year preset; retain other ranges and the 366-day bound. Year navigation stays within the loaded range without additional reads. Preserve record-count semantics, outside-range/future/zero distinctions, 48dp targets and horizontal scrolling. No writes, schema or dependency changes. See docs/verification/REPORTS_PRESENTATION_VERIFICATION.md for acceptance gates.

Approved report chart diversification (2026-11-30): Overview and cash flow prioritize signed Jalali monthly income/expense columns and positive category donuts with nonpositive disclosure. Filtered occurrence status distribution uses report-row counts, not cycle entitlement. Short temporal dimensions use vertical columns without changing exact rational averages or ranks. The read-only Saturday-first Jalali heatmap counts unique filtered durable income/expense/refund and classified reversal records on their own transaction dates; originals and reversals are separate records, not active payments. Exclude own-account transfers and never infer app usage or source completeness. Distinguish future, outside-range and zero-record days; preserve 48dp targets through horizontal scrolling. Reuse existing snapshots without additional reads, writes, schema or dependencies. Actual recording-time activity is not included. See docs/verification/REPORTS_PRESENTATION_VERIFICATION.md for evidence and independent/device gates.

Approved temporal financial analysis (2026-11-30): More > Reports offers read-only Jalali weekday, clipped week-of-month (day 1 through first Friday), day-of-month, month and season analysis. Count actual past days through yesterday, including zero-transaction days without claiming source completeness; nonexistent days have no sample/rank. Use exact totals and rational daily/period averages, tied daily-average ranks and weighted other-day comparison only with a positive baseline. Separate currencies and income/expense; retain reversal-on-own-date and allocation-share tag semantics. Extend shared filters compatibly for multiple accounts. The five-Jalali-year bound applies only to the bounded temporal reader, not legacy 366-day reports. Read coherent gated date-bounded finance and exact dependencies, not unrelated tables or all entries. No writes, schema or dependencies. See docs/REPORTS_VERIFICATION.md for evidence and separate device/independent gates.

## Approved bank SMS confirmation integrity (2026-12-12)

Explicit final confirmation accepts the visible receipt-component proposal as the effective reviewed report time and linked transaction time, without an additional acknowledgement. Fill only missing components from that SMS's receipt; preserve known extraction and explicit overrides. Compose the transaction proposal independently of any independent report-time override. Preserve immutable originals and receipt/reviewer provenance; this is not retrospective inference or permission to use receipt time for automatic matching. This supersedes older receipt-null report-time rules only after explicit final acceptance.

Preserve subminute precision when a minute picker confirms an unchanged minute or only the date changes. Under fresh writer admission, reject missing/ambiguous, wrong-account or after-boundary links for agreeing latest reports with a typed actionable review error; never widen the historical boundary to a whole minute or include independent later transactions. Expose read-only diagnostics through existing evidence review/recovery; never silently repair old records. Comparison previews distinguish report-time ledger, discrepancy, subsequent effects/count, current ledger and predicted current after adjustment. A successful commit followed by refresh failure is not a failed save; retry refresh only and retire the committed preview. New comparison periods exclude previous evidence, not ledger/reconciliation effects or history, and wait for eligible new evidence.

No schema or dependency change is authorized. Strict existing backup metadata validation and writer/revision guards remain required; same-schema older writers unaware of these semantics are not approved. Synthetic source review and local tests are not device repair or release acceptance. See docs/verification/BANK_CONFIRMATION_ACCEPTANCE.md for evidence and open gates. Device-data repair requires a separate explicit authorization.

# AGENTS.md — Personal Commitment Manager

Approved Google personal-account admission (2026-12-15): Require fully verified Google identity (signature, issuer, Web audience, expiry, fresh one-use nonce and stable subject), reject hosted-domain accounts, and require explicit initially unchecked user attestation “این حساب شخصی من است”. This combines technical verification with user attestation, not proof of legal personal ownership. Bind Drive authorization and every official AuthorizationClient.authorize renewal to that same verified account; request only drive.appdata. Never expose tokens or private paths to Flutter/logs. Preserve secure-vault generation/owner admission, isolated authorization-package gating until an approved runtime route supports real use, and existing backup/restore safeguards. No device/account operation, installation, repair, release/version bump or commit/push is authorized by implementation work. See ADR 0027 and docs/CLOUD_BACKUP_DEVELOPMENT.md.

Approved Inbox manual transfer action (2026-12-05): show the secondary counterpart action inside the ordinary card's action group only when the already-loaded suggestion set contains a candidate under the existing manual counterpart predicate. Preserve manual access to delayed, different-amount and unresolved-unit/time candidates; do not substitute automatic-pair criteria or infer confirmed transfers. Disable the action while that card's command is pending. Preserve existing picker/review/confirmation, no-write cancellation, refresh and paired-card/Today behavior; add no reads, persistence or dependencies. See docs/verification/INBOX_PRESENTATION_CONSISTENCY_VERIFICATION.md.

Approved Inbox SMS card summary (2026-12-05): keep expandable evidence/details and existing commands. Show amount/direction, available bank/sender, received date/time and extracted or reviewer-selected transaction date/time in the collapsed ordinary card, without substituting receipt/import time for transaction time. Show an existing account proposal explicitly as proposed, never as identified; move absent-account guidance and known-unit provenance into details. Keep unresolved unit/date, duplicate warnings and original transfer evidence visible. Do not invent missing fields, change account inference, consent, persistence or paired-transfer/Today consumers. See docs/verification/INBOX_PRESENTATION_CONSISTENCY_VERIFICATION.md.

Approved bottom-sheet dismissal consistency (2026-11-30): ordinary form sheets dismiss by downward drag as cancellation, without implicit writes, rejection or queue advancement. Preserve each route's existing draft policy and independent outside-tap policy. Block drag and Back while a command is in flight; framework drag dismissal bypasses PopScope, so command-bearing sheets must keep handles inside the shared dismissal guard, not in the modal host. Retain coordinated scrolling/extent behavior for draggable browsing sheets. See docs/verification/SHEET_DISMISSAL_VERIFICATION.md.

Approved own-account SMS transfer pairing (2026-11-29): explicitly confirm two pending/edited SMS suggestions with opposite directions, equal exact canonical amounts and distinct active same-currency accounts in one fresh-writer-admitted transaction. Preserve both original sources, independent balance observations and append-only decisions; stable replay must never duplicate money, including after grouped cancellation. Automatic candidates require unique full account evidence, resolved units and actual source timestamps within 10 minutes; ambiguity requires selection and delayed counterparts remain manually selectable. Pair dismissal is durable and pair-specific, not SMS rejection. No inferred fee, receipt-time inference or income/expense bypass is allowed. Browsing/cancellation writes nothing. Finance grouping must precede pagination and respect account filters/focused history. Strict backup preservation and older-writer/native/independent gates are required. See docs/verification/SMS_TRANSFER_PAIRING_VERIFICATION.md.

Approved retirement of descriptive transaction-to-commitment association (2026-11-29, latest decision): remove create/change/unlink UX rather than rename or collapse it. Determine relationship focuses on occurrence monetary allocation and explicit independent remainder review. Preserve durable descriptive heads/history, strict backup validation and compatibility; never delete evidence or convert it into allocations. Associations are historical context only, never active badge/count semantics or a primary reports feature. Retained display must be secondary, clearly labeled read-only historical context. Preserve real allocation browsing, badges, payments and writer/revision safeguards. No schema or dependency change. This supersedes earlier descriptive authoring and active association badge/browsing instructions below. See docs/CONTEXTUAL_RECONCILIATION_VERIFICATION.md.

Approved bank-reported balance UX (2026-11-29): explicit SMS transaction confirmation already atomically persists its independent bank observation; complete reports require no second approval. Select by valid actual source report/transaction time, never receipt or confirmation order. Retain older reports without superseding newer ones. Equal-time equal-canonical-amount reports agree; conflicting latest amounts or unknown time/unit must not be guessed. Account cards show only the latest reliable reported amount/time and concise exceptional state, not a per-report approval queue. Explicit read-only history retains existing evidence review/edit and dependency recovery; refresh history and cards after commands. Ledger balance stays independent; never auto-reconcile, adjust or register fees. Preserve writer/revision/backup safeguards, with no schema or dependency change. This supersedes the earlier rule that every equal timestamp is ambiguous. See docs/BANK_BALANCE_VERIFICATION.md for bounded evidence and independent/native gates.

Approved relationship card menu navigation (2026-11-29): commitment action sheets expose read-only related transactions when active or retained historical relationships exist, using a fresh gated summary at explicit menu opening. Transaction menus separately expose read-only linked commitments for relationship/history records, without replacing determine-relationship or changing edit taps. Reuse the shared durable relationship list and existing Details/focused Finance callbacks; include former descriptive destinations as clearly labeled retained history. Browse/Back/cancel write nothing, and returning from nested commands refreshes retained routes without replacing drafts. No per-card detail reads, schema or dependency change. See docs/CONTEXTUAL_RECONCILIATION_VERIFICATION.md for acceptance and independent/device gates.

Approved relationship card badges (2026-11-28): use a shared neutral, noninteractive link-icon/text presence badge, never payment/settlement/success styling. Transaction labels distinguish descriptive-only, active allocation-only, both and retained history-only; commitment counts deduplicate active transaction IDs across association and allocations. Reversed transactions contribute history only. Read centrally derived summaries through coherent gated durable batches at list-load boundaries, aligned with Finance pagination; never invoke the full detail reader per card or write while browsing. Preserve existing taps, filters, drafts and command refresh contracts. Coverage and deliberately unchanged contextual consumers, performance limitations and independent/device gates are recorded in docs/CONTEXTUAL_RECONCILIATION_VERIFICATION.md. No schema or dependency change is required.

Approved bidirectional financial relationship browsing (2026-11-28): existing transaction relationships open each linked commitment, including descriptive association and all retained allocation destinations, occurrences and shares. Commitment Details opens deduplicated related transactions through the existing focused Finance route, showing total/direction/date/account/note separately from this owner's allocation shares. Descriptive association is amount-free, never payment. Read through a coherent gated durable application reader; browsing and Back write nothing. Retain reversed/corrected allocation history, reversed transactions and archived context truthfully without reassignment. Returning from explicit commands refreshes retained routes without replacing their drafts or weakening confirmation/revision/queue contracts. No schema or dependency change is required. See docs/CONTEXTUAL_RECONCILIATION_VERIFICATION.md for bounded evidence and separate device/independent release gates.

Approved relationship allocation presentation (2026-11-28, latest revision): selecting an occurrence opens the shared form sheet automatically. Visibly suggest the fresh durable transaction remainder as editable allocation, never silently clamp to target capacity. For a missing expectation with no retained target draft, automatically and visibly prefill editable expected TOTAL from the ORIGINAL durable transaction amount, not remainder; keep confirmation unchecked. This supersedes the earlier empty-total/explicit-shortcut-only requirement. Total is independent from allocation and may exceed the transaction. Preserve same-target route drafts, including user clearing, on reopen/refresh. Existing expectation is read-only. Downward drag dismisses without writes or queue/navigation completion and retains the target draft; block dismissal while saving. Stale refresh requires explicit reconfirmation; preserve atomic admission and queue/navigation contracts.

## Approved occurrence-only expectation during relationship allocation (2026-11-28)

The transaction relationship page may explicitly create a financial expectation for the selected occurrence only, then allocate in one atomic command. Show the suggested direction from the durable income/expense transaction; require an explicitly confirmed editable total separately from allocation, using only the approved visible original-amount suggestion above, with no unconfirmed inferred total or uncapped payment mode. Admit the SQLite writer before decision reads; compare durable transaction/account/review revision, owner/cycle/occurrence, expectation-set state and allocation capacity. Reject stale, ambiguous, wrong-currency, historical/inactive and over-capacity requests with typed errors; retain drafts and never silently clamp. Opening/cancellation writes nothing. Do not alter commitment kind, other occurrences/series, ledger money, results or entitlement; descriptive associations remain separate. Preserve existing cycle guards and existing expectation/allocation backup semantics. See docs/CONTEXTUAL_RECONCILIATION_VERIFICATION.md for acceptance and separate independent/device/older-writer gates.

## Approved result-owned text evidence (2026-11-25)

Text evidence remains owned by its original Actual. Explicit create/edit/discard is permitted for current and earlier results of a still-active cycle, including reopened occurrences and paused/archived owners; completed cycles are read-only. Retain immutable originals and append revisioned history under fresh SQLite writer admission with owner and expected-revision checks. Reopening never transfers or deletes evidence. Evidence alone has no money, status or entitlement effects. Preserve history and durable append ordering through cold reopen and strict personal backup validation. Result notes are captured at result recording, not overwritten. See docs/SCHEDULE_ACTUAL_VERIFICATION.md for bounded evidence, legacy ordering limitations and separate independent/device/older-writer gates.

## Approved descriptive financial relationships (2026-11-24)

A transaction may explicitly associate with one commitment without an occurrence. This is descriptive only, never settlement, debt, credit, account effect or independent-remainder review. Create/change/unlink append revisioned history under fresh SQLite writer admission, checking durable transaction, account, target and expected revision atomically. Preserve heads/history through cold reopen and strict personal-backup validation. Financial correction must not transfer the association. Today retains the remainder until valid allocation or explicit independent review; reports distinguish association from settlement. New allocations are bounded by transaction remainder and same-currency outstanding expectation; retain legacy allocations without rewriting or transferable credit. See docs/CONTEXTUAL_RECONCILIATION_VERIFICATION.md for the contract and separate independent/device/older-writer gates.

This file is the repository-level execution contract for human developers and AI coding agents.
It defines **how PlanAct must be implemented**, while `docs/product/PRD.md` defines **what product behavior must exist and why**.
Read both files before changing product behavior. Read `docs/DESIGN_SYSTEM.md` before meaningful presentation or design-system work. If implementation guidance and product behavior appear to disagree, follow the source-of-truth hierarchy in Section 19 and do not silently invent a compromise.

## Project documentation language — approved decision 2026-11-11

All new documentation and explanatory sections added to or rewritten in existing documents must use fluent, readable, natural Persian. Existing English text does not authorize new English explanations. This rule covers acceptance contracts, implementation plans, architecture decisions, test and verification reports, limitations, and release notes. Headings and explanations must be Persian, with readable right-to-left layout.

**Explicit exception: `AGENTS.md` must be maintained in English, including new and rewritten instructions.** This exception does not extend to other project documents; the PRD and feature verification records remain subject to the Persian documentation rule.

File names and paths, code and interface identifiers, executable commands, official technology names, quotations, and raw tool output may retain their original form; surrounding explanations must follow the document's required language. Translation must preserve technical meaning, evidence, limitations, and acceptance status. This policy aligns with the documentation-language section in the [PRD](docs/product/PRD.md) and does not authorize broad translation or rewriting of unrelated legacy documentation.

User-approved translator metadata exception (2026-11-16): ARB message and placeholder descriptions must be English so future translators can understand their context. Reuse shared keys for semantically identical copy; identical Persian text with different translation contexts may remain separate with an English `x-planact-distinct-context` rationale. This exception covers technical catalog metadata, not surrounding project documentation.

## SMS pairing writer compatibility boundary (2026-11-30)

Schema 21 persists SQLite version guards that reject the known previous Drift writer during its downgrade callback; a version bump or ignored metadata alone is not protection. Preserve these guards in strict backup validation and require matching SQLite and metadata versions in native alarm admission. Never remove guards to permit downgrade or destructively recreate a rejected database. Stop old processes before upgrade; this boundary does not authenticate arbitrary SQL clients or already-open legacy connections. Keep actual previous-writer rejection and forward-preservation tests. See docs/adr/0026-sms-pairing-writer-admission.md; device and independent acceptance remain separate.

## 1. Product mission

The product answers three questions reliably:

1. What was supposed to happen?
2. What actually happened?
3. What needs attention now?

The core lifecycle is:

`Plan → Schedule → Remind → Action → Actual → Reconcile → Done`

The product is **not** primarily a calendar, to-do list, reminder app, expense tracker, or accounting package. Those are views/subsystems around the commitment lifecycle.

## 2. Non-negotiable product principles

- **Local-first / offline core.** Core use cases must work without internet, backend, cloud account, or cloud AI.
- **Privacy by design.** Personal and financial data stays on-device by default.
- **Automation first, AI later.** Prefer deterministic rules, parsers, heuristics, and local algorithms before ML/AI.
- **Human in the loop.** Suggestions may be automated; important historical, financial, matching, and entitlement changes require explicit user confirmation unless the rule is deterministic and previously approved.
- **Simple UI, rich domain.** Absorb complexity in domain rules instead of exposing long forms and settings.
- **History is a feature.** Reschedule, cancellation, correction, matching, entitlement use, and financial corrections must not silently destroy history.
- **Deterministic core.** Time, status, balance, entitlement, and reconciliation calculations must be explainable and testable.
- **No silent mutation.** Do not silently change dates, amounts, matches, balances, or consumed sessions.
- **User-controlled backup.** Offline-first must not mean data-loss-prone.
- **Persian-first experience.** The primary product language is Persian; user-facing labels, actions, statuses, errors, empty states, accessibility text, and onboarding copy must be Persian unless a documented exception exists.
- **RTL by default.** The application UI must use right-to-left layout semantics correctly. Do not achieve RTL by manually reversing lists or hard-coding directional padding/icons; use Flutter directionality and start/end-aware layout APIs.
  User-approved 2026-10-18 quick-add repair: keep one stationary floating + at logical end above root navigation. Root content continues to navigation; protect final targets with scroll-content clearance instead of a full-width reserved action row. Standalone pages without + retain ordinary padding. See docs/UI_MIGRATION_VERIFICATION.md.
  User-approved 2026-10-14 Android subpage motion enters from logical end and exits there on Back (left in RTL), through the shared theme and inherited directionality; honor reduced motion. See docs/DESIGN_SYSTEM.md and docs/UI_MIGRATION_VERIFICATION.md.
- **Jalali calendar for users.** User-facing dates, date pickers, calendar views, recurrence editing, and date-related summaries must use the Persian (Jalali) calendar and Persian locale conventions. Domain persistence must retain unambiguous, testable date/time semantics and must not conflate display-calendar conversion with stored instants or local dates.
- **Locale-aware formatting.** Persian digits, weekday/month names, number formatting, and pluralization must be handled through locale-aware presentation code, not scattered string replacements.
- Application-owned Persian copy belongs in `lib/l10n/app_fa.arb`, with stable semantic keys, descriptions and placeholder contracts. Widgets use the registered generated localization resources. Pure-domain/context-free compatibility defaults are generated from the same catalog, never maintained separately; do not import Flutter localization into domain code. Parser vocabularies, source datasets, currency identity and persisted/user-authored text are not blanket translation targets. The current migration is Persian-only foundation; another language requires explicit localization of default-copy boundaries and separate direction/calendar/formatting/platform acceptance. See [localization verification](docs/LOCALIZATION_VERIFICATION.md).
- Monetary fields and displays must group integer digits from the right in threes while preserving sign, precision and canonical stored values. Inbox review may visibly suggest the app default for ambiguous SMS units only when explicit reviewer saving persists the choice; source evidence and historical amounts must remain intact.

## 3. Current implementation baseline

- Client: **Flutter**.
- Local database: **SQLite via Drift**.
- Core domain must not depend on Flutter widgets, Drift tables, platform notification APIs, SMS APIs, or file-system APIs.
- Repository interfaces live in domain/application-facing code; persistence implementations live in data/infrastructure code.
- Notifications, backup/restore, SMS/import, secure storage, and future AI are adapters behind interfaces.
- State-management library is intentionally not fixed here. Reuse the existing project choice. If none exists, do not introduce one before the UI milestone without an ADR.

## 4. Preferred repository structure

For a new repository, use feature-first organization with explicit layers. If an established repository already has a coherent structure, preserve it instead of refactoring for aesthetics.

```text
lib/
  core/
    errors/
    ids/
    time/
    money/
    database/
    logging/
  features/
    commitments/
      domain/
      application/
      data/
      presentation/
    scheduling/
    sessions/
    reminders/
    today/
    calendar/
    actuals/
    finance/
    reconciliation/
    inbox/
    automation/
  app/

test/
  unit/
  repository/
  scenario/
  integration/
  fixtures/

docs/
prompts/
```

Do not create generic `utils/`, `helpers/`, or `services/` dumping grounds. Put behavior next to the domain it belongs to.

## 5. Dependency direction

Allowed direction:

`presentation → application → domain`

`data/infrastructure → domain/application contracts`

Domain code must not import UI, persistence, or platform packages.

A UI event must call an application/domain command or use case. **UI code must never directly mutate database tables.**

## 6. Domain model invariants

User-approved 2026-10-14 checklist scope: a commitment may own one shared checklist
(for example shopping tasks), independent from cycles and occurrences. Preserve
stable item identity, checked state, reversible removal and append-only revisions;
admit writes against fresh owner status and revision transactionally. Checking all
items never completes an occurrence/commitment, records money or consumes credit.
Keep heads and retained snapshots in personal backups. Search exposes existing
type-specific commands with their confirmation/Undo rules; browsing remains read-only.
See docs/adr/0024-commitment-checklists.md and docs/CHECKLIST_VERIFICATION.md.

### 6.1 Commitment hierarchy

```text
Commitment
  └─ CommitmentCycle
       ├─ ScheduleDefinition
       ├─ SessionPolicy / EntitlementPlan (optional)
       ├─ Occurrence*
       │    ├─ ReminderInstance*
       │    └─ Actual / Evidence*
       └─ ReminderRule*
```

- `Commitment` is the stable concept, e.g. “music class”.
- `CommitmentCycle` is a registration/term/package/active period. Buying a new package creates a new cycle; do not rewrite the old one.
- `Occurrence` is one scheduled instance.
- `Actual/Evidence` records what happened.

Successive-cycle checkpoint (2026-11-24): explicit Details commands complete the
active cycle only after recorded occurrences are resolved, using a user-selected
actual local end date, then create an independent next cycle under the same owner.
Admit both commands against fresh durable owner/cycle/occurrence state and a
cycle-set token under SQLite writer admission; creation and dependent intent are
atomic. Permit one active cycle and no overlap with retained prior completion or
recorded dates. Never transfer credit, debt, results, payments or reminder rules.
Completed cycles are read-only; owner archive/restore must not reactivate them.
Keep approved historical date/result edits for still-active cycles of paused or
archived owners, without notification delivery. Details selects an explicit cycle;
reports and history retain all cycles. No schema migration alone can establish
older-writer safety. See docs/SCHEDULE_ACTUAL_VERIFICATION.md for bounded evidence
and independent/device release gates.

### 6.2 Status separation

Commitment lifecycle is separate from occurrence status.

Typical commitment states:

`Active | Paused | Archived`

Typical occurrence states:

`Scheduled | Due | Completed | Skipped | Cancelled | Rescheduled | Overdue`

Completed/cancelled/skipped occurrences are historical records. Do not hard-delete them in routine operations.

### 6.3 Schedule is not entitlement

User-approved 2026-10-14 counted progress: Details charts use the explicit durable schedule count, never the generated horizon or entitlement balance. Keep completed, cancelled, skipped and unresolved counts distinct. Financial progress uses active confirmed settlement allocations, excludes reversed transactions and keeps partial payments separate; occurrence completion never proves payment. Read one coherent gated production snapshot, retain unknown/ambiguous history visibly and never mutate data while projecting progress. See docs/UI_MIGRATION_VERIFICATION.md.

This is a core invariant:

- **Schedule** answers: “When should a session happen?”
- **Entitlement** answers: “How many sessions/units does the user still have a right to consume?”

Teacher cancellation, allowed absence, no-show, makeup session, holiday, pause/freeze, and term extension must be modeled through policy + ledger + occurrence history, not UI special cases.

User-approved 2026-10-14 authoring scope: the general Add Commitment form does not expose session credit or a no-package summary. Recurrence count remains scheduling only and must not infer or grant entitlement. Preserve existing entitlement models, records, reports, correction commands and backup semantics. A separate session-package authoring path is deferred until explicit Grant/Consume/remaining-credit behavior has a complete accepted user journey; hiding the field does not complete that capability. See docs/UI_MIGRATION_VERIFICATION.md.

### 6.4 Entitlement is ledger-based

Remaining sessions/units are derived from an entitlement ledger.

Allowed entry concepts include:

`Grant | Consume | Restore | Adjustment | Expire | Refund`

Never maintain a second independent mutable “remaining sessions” counter as a source of truth. A cached value is allowed only if it is rebuildable and verified against the ledger.

Independent correction checkpoint: count termination and package credit are separate preview/confirmation commands. Signed Adjustment units correct granted credit, never consumption; other ledger concepts retain positive units and persisted enum indices stay stable. Fresh transactional writer admission, protected history, append-only audit and post-commit reminder reconciliation are required. The bounded experimental Details path is Partial, with older-reader compatibility and independent acceptance gates recorded in [correction verification](docs/COMMITMENT_CORRECTION_VERIFICATION.md); schema compatibility alone does not prove semantic downgrade safety.

### 6.5 Financial balance is ledger-based

User-approved 2026-11-21 current-transaction metadata: financial correction must copy fresh durable tag memberships to the replacement atomically with reversal, replacement and operation evidence, retaining original memberships. Preserve the category when no replacement category is supplied. The form retains the existing note; explicit edits or clearing apply only to the replacement. Subsequent corrections copy the current owner, not the chain root. Do not copy financial allocations, relationship-review decisions or SMS provenance. Do not backfill old replacements heuristically. This supersedes earlier no-tag-copy limitations; see docs/verification/TRANSACTION_CORRECTION_CLARITY_VERIFICATION.md.


User-approved 2026-11-21 Finance display preference: “نمایش سوابق اصلاح تراکنش‌ها” defaults off. Filter only centrally proven correction history (superseded originals/intermediate replacements and correction reversals) before main-list counts/pagination; retain only unreversed current replacements. Cancelling a final replacement never resurrects earlier versions. Ordinary cancellation reversals and unknown legacy evidence remain visible. Focused records and related chains stay accessible; never filter ledger balances, reports or Calendar. Persist before publishing, retain prior effective value on failure with Persian retry feedback, and preserve metadata through restart/backup.

User-approved correction-record clarity: derive read-only transaction roles and
related chains centrally from explicit durable financial operation evidence and
validated reversal relationships, never arbitrary reference IDs, SMS references,
notes or timestamp proximity. Distinguish correction from cancellation reversals;
retain user notes separately from system explanations. A replacement remains a
valid entry only while unreversed; repeated corrections preserve the entire chain.
Role projection must not mutate money, allocations or historical records. Missing
legacy evidence stays unknown. See docs/verification/TRANSACTION_CORRECTION_CLARITY_VERIFICATION.md.

User-approved 2026-11-21 transaction-note repair: when only an income/expense
note changes, preserve the existing entry ID and all financial fields, source,
tags, allocations and relationship decisions; do not reverse or replace money.
Compare fresh durable state and a monotonic note revision under SQLite writer
admission, updating only the note and appending before/after history atomically.
Reject stale/reversed entries; no-op saves add no history. Financial-field changes
retain the existing explicit correction confirmation and reversal path. Preserve
note heads/history in personal backup; unchanged schema does not approve older
writers. See docs/verification/TRANSACTION_NOTE_EDIT_VERIFICATION.md.

User-approved 2026-11-21 bank report review form: when the report unit is unknown,
propose the persisted money-unit preference visibly and pin it for the open form.
Preserve known source/reviewed units and source amounts; never reinterpret known
reports through Settings. Opening/cancellation writes nothing; only explicit review
confirmation persists the proposed unit through the existing revision-checked command.
Use shared spacing tokens between review controls. See docs/verification/BANK_REVIEW_FORM_VERIFICATION.md.

Bank evidence review checkpoint (2026-11-16, step 1): preserve incomplete independent
balance evidence without borrowing transaction units, Settings or receipt time.
Keep original observations immutable; explicit account/amount/unit/time review,
invalidation and reactivation append versioned before/after snapshots with monotonic
per-observation revisions after fresh SQLite writer admission and state comparison.
Evidence review must not change ledger entries, transactions, tags or allocations;
ledger reversal does not invalidate evidence. Dependency recovery is a separate explicit
preview/confirmation command: conservatively reverse every active reconciliation in
both affected accounts, newest report boundary first, under one fresh SQLite writer
admission and compare all preview tokens before any reversal. Reuse exact stable
financial reversals and append UndoJournal evidence atomically. Ordinary cancellation
of an older reconciliation is blocked while a newer one remains active. Account,
evidence-review and backdated Inbox routes share recovery; retain drafts and require
explicit retry, never auto-save, auto-confirm or auto-reverse.
Preserve legacy observations and review history through cold reopen and
strict backup snapshot validation; unchanged schema does not approve older writers.

SMS bank-balance checkpoint (2026-11-11, Partial): reported balances are immutable
source observations, separate from the ledger and ordered only by complete source
transaction time. Receipt/import/confirmation order never establishes recency;
conflicting equal-time balances or unknown times block reconciliation. Preserve independent balance-unit
evidence and canonical integer IRR. Explicit reconciliation compares corrected
ledger history through the report boundary; known fees are expenses and unknown
differences are signed adjustments, never inferred income/expense. Fresh SQLite
writer admission and preview comparison must commit decision metadata with the
entry. The bounded implementation rejects backdated effects until the relevant
reconciliation is reversed; do not bypass this guard or silently double count late
imports. Source correction, full recovery journeys, older-writer safety and native/
independent acceptance remain open in docs/BANK_BALANCE_VERIFICATION.md.

Financial accounts include bank accounts, cash wallets, digital wallets, and potentially credit accounts later.

- Store money as integer minor units, never floating-point.
- Account balance must be rebuildable from account entries.
- A transfer between the user’s own accounts is **not** income and **not** expense.
- A correction/reversal must leave an audit trail; do not erase history.
- User-approved 2026-11-14 transaction account correction: Finance correction may assign an income/expense replacement to a different active same-currency account. Reverse the original in its original account and append the linked replacement atomically under fresh writer admission; validate both accounts, disclose both balance effects, and never model this as an own-account transfer. Preserve original SMS evidence and financial allocations without automatic reassignment, with explicit pre-save disclosure. The later approved descriptive-metadata rule above copies tag memberships to the replacement without removing original memberships. See docs/TRANSACTION_ACCOUNT_CORRECTION_VERIFICATION.md.
- User-approved Undo repair (2026-10-14): new financial reversals use the stable reversal enum and exactly negate the original signed integer effect. Transactional fresh writer admission rejects repeated cancellation; transfer cancellation covers both legs and recorded fees with explicit disclosure. Versioned append-only Undo evidence in the existing metadata extension store must survive restart and backup, with durable per-owner heads rejecting superseded operations. Known legacy compensation cannot be silently rewritten or cancelled twice. Lifecycle Undo restores recorded prior status; legacy archive restoration to active must be disclosed. Schedule Undo retains every definition and uses forward versioning for series restoration. See ADR 0007 and SCHEDULE_ACTUAL_VERIFICATION.md; unchanged schema does not establish older-writer safety or release acceptance.
- Accounts with history should be archived, not hard-deleted.

## 7. Scheduling rules

Supported schedule modes must be able to represent at least:

- One-off.
- Open-ended recurring.
- Fixed date-range recurring.
- Fixed count.
- Manual package.
- Hybrid recurrence + entitlement.

Occurrence generation rules:

- Generate future occurrences in a bounded horizon; do not materialize infinite series.
- Generation must be idempotent.
- Past or manually edited occurrences must not be regenerated.
- Recurrence edits must not rewrite completed history.
- Use schedule versioning for “this and following”.
- Editing a series must support at least: `only this occurrence`, `this and following`, and `entire active cycle` when safe.

Time semantics must distinguish:

- Floating local wall-clock time (e.g. class every Saturday at 18:00).
- Fixed instant (e.g. a globally fixed webinar/flight time).
- All-day local date (e.g. insurance renewal date).

Do not convert date-only values to midnight UTC as a storage shortcut.

Month-end, leap-year, DST, timezone changes, holidays, pauses, conflicts, and schedule changes are explicit edge cases, not afterthoughts.

Monthly/yearly recurrence must persist its reference calendar and original day/month anchors independently of display conversion. The user-approved 2026-10-10 missing-day policy clamps to the last day of the same target month without changing the original anchor (Jalali Esfand 30 returns in leap years). Never implement annual recurrence by adding a fixed number of days. Legacy rules without calendar metadata retain their original Gregorian semantics; do not silently reinterpret them or repair saved dates/history. Bounded rolling materialization is an explicit startup/resume application command, not a read-side effect. Production generation must read fresh state transactionally, respect effective schedule-version boundaries and insert new logical slots without updating occupied manual/resolved/historical rows; reminder and financial generation intent must commit with those new rows. See docs/MONTHLY_YEARLY_RECURRENCE_VERIFICATION.md for evidence and unresolved acceptance gates.

Long-term hybrid scheduling (user-approved 2026-10-12): count and inclusive end-date termination are durable rules independent of operational generation horizons (including legacy 90 days). Counts count logical recurrence slots, not persisted, completed or active rows. Details and Calendar may read bounded future previews alongside recorded history, without writes, fake occurrence IDs or automatic notification/financial/session effects. Only explicit preparation admits a real occurrence: acquire transactional writer admission, re-read active owner/cycle, versions, exact metadata/templates and original/current occupancy, reject stale/past/ambiguous slots, then insert occurrence and dependent reminder/financial intent atomically. Delivery remains post-commit. Preview must preserve legacy calendars, anchors, historical statuses and count phase; occupied manual/resolved rows suppress duplicates. No past backfill or silent history repair is authorized; missed past materialization remains an unresolved explicit recovery decision. See [hybrid ADR](docs/adr/0019-long-term-hybrid-commitments.md) and [verification](docs/MONTHLY_YEARLY_RECURRENCE_VERIFICATION.md).

## 8. Session-policy rules

The domain must support configurable policies including:

- Provider cancellation consumes or does not consume entitlement.
- User cancellation notice threshold.
- Late cancellation consumption.
- No-show consumption.
- Free absence quota.
- Holiday/facility closure consumption.
- Whether a makeup occurrence is required.
- Auto-extension until units are consumed.
- Maximum extension date when contractually limited.
- Partial unit consumption as a future-compatible concept.

Required reference scenarios:

- Fixed-term language class.
- Four-session music package where teacher cancellation does not burn a session and may extend actual end date.
- Ten-session swimming package with two allowed absences and later sessions appended to the end.
- Freeze/pause period.
- Makeup session cancelled again.

`plannedEndDate` and `actualEndDate` are separate concepts.

## 9. Reminder rules

User-approved 2026-10-14: optional Android alarm delivery is separate from ordinary
notifications and occurrence completion. Legacy reminders stay notifications.
The native adapter must use OS scheduling without a continuously running Flutter
process, fresh transactional SQLite admission, bounded playback and durable explicit
snooze. Stop/snooze must not write occurrence, money or session outcomes. Backup/restore
must suspend native DB access and rebuild intent after replacement. Native schema,
enum and time coupling and older-writer limitations require independent acceptance;
see [ADR 0022](docs/adr/0022-optional-native-alarm-reminders.md) and
[alarm verification](docs/ALARM_REMINDER_VERIFICATION.md).

- `ReminderRule` defines the relative/absolute rule.
- `ReminderInstance` is the concrete scheduled notification.
- Rescheduling an occurrence must cancel/recompute future reminder instances.
- Cancelled/skipped/completed occurrences must not retain unnecessary active notifications.
- Snooze must not mutate the base rule.
- App restart/reboot must reconcile upcoming reminders.
- Platform notification IDs are not portable backup data; reminders are rebuilt after restore.
- Avoid orphan and duplicate notifications.

## 10. Actual, history, and reconciliation

User-approved 2026-10-14 calendar notes: Global Add offers independent notes with
title, optional description, explicit Jalali local date and shared identity color.
Notes appear in Month and Week and may be explicitly edited with revision checks
and retained snapshots. They must never create commitments, occurrences, overdue
attention, reminders/notifications/alarms, money or entitlement effects. Preserve
notes in personal backup; see ADR 0023 and docs/CALENDAR_NOTES_VERIFICATION.md.

Actual/Evidence may represent:

- Completion.
- Attendance.
- Outcome such as cancellation, missed/no-show, partial.
- Note.
- Local document/evidence reference later.
- Transaction link.

Planned-vs-actual logic belongs outside UI and must be testable.

Financial matching between transactions and occurrences is many-to-many to support partial payments, multiple payments, overpayment, and corrected matches.

Transaction relationship review is separate from real matches, categories and tags. Only explicit confirmation may resolve an unmatched remainder as independent; navigation/cancellation is not review. Persist append-only independent/reopened decisions with transaction amount, allocation/history fingerprints and monotonic per-transaction revision. Undo/reopening appends history; it must not reverse financial entries or remove matches. A changed amount or allocation history invalidates the old decision for the current remainder, without deleting it. Today must classify eligible unreversed income/expense remainders through the domain projection, not suppress a whole transaction because any active match exists. Production allocation admission and review compare-and-append must validate fresh durable state transactionally; CommandGate alone is not serialization. New review history belongs in personal backup logical preservation and schema compatibility tests. See docs/adr/0015-transaction-relationship-review.md.

## 11. Persistence and migration rules

Approved personal occasion global search (2026-12-13): Add an independent occasion result/filter to the existing coherent gated search snapshot. Search title, description and catalog-derived localized type names across all nondeleted durable heads, regardless of Calendar visibility or date proximity; annual occasions appear once, never as projected occurrences. Reuse the shared occasion card in anchor-only mode, showing the original Jalali month/day, known original year or explicit unknown year, type and annual/one-off status. The body is inert; explicit Edit and confirmed Delete reuse the existing guarded commands. Preserve query/filter/scroll across refresh; post-commit failures retry reads only, never commands. Retain revision/history/tombstone, writer-admission and backup contracts. No schema, dependency or device repair change. See docs/SEARCH_VERIFICATION.md for local evidence and separate device/independent release gates.

Global search (user-requested 2026-10-14) is a read-only local projection of current durable commitments, financial entries, calendar-note heads and accounts, including clearly labeled history/archive. Search normalization must never rewrite stored text. Keep query/index state transient, read production data through application contracts and a coherent gated SQLite snapshot, and preserve existing confirmation/revision rules when opening editable results. See docs/SEARCH_VERIFICATION.md.

Reporting checkpoint (2026-10-13): personal reports are read-only projections of
coherent durable snapshots. Use occurrence dates for performance/settlement,
transaction dates for cash, and ledger entries through the selected end day for
credit/account balances. Keep future previews separate from recorded effects.
Missing Grant history must be disclosed, never synthesized from configured package
units. Tag/subject allocation views must not count a whole shared payment as each
subject's cash. Account balance remains a full-ledger projection even when detail
rows are tag-filtered; disclose that exception in the report. See
[report verification](docs/REPORTS_VERIFICATION.md) for bounded scope and evidence.

Financial chart extensions retain integer projections, separate currencies and
confirmed allocation semantics. Financial overdue uses occurrence due time/date
and unpaid remainder independently of occurrence completion. Daily balance lines
use the full account ledger; preceding equal-length civil-day comparisons preserve
all filter dimensions. Donut shares exclude nonpositive category totals with
explicit disclosure, never silently discard correction evidence. Recurring expense
reports require explicit recurring commitment kind, never infer debt or forecast
unrecorded payments. Chart geometry alone may use floating point.

- Use foreign keys, indexes, transactional writes, and explicit migrations from the beginning.
- Use stable IDs independent from local row auto-increment. UUIDv7 or ULID are acceptable implementation choices; record the final choice in an ADR.
- Every schema change requires a forward migration and tests using older-version fixtures.
- Destructive migrations require an explicit approved decision and safe backup path.
- Derived caches must be rebuildable.
- Historical financial records, resolved occurrences, entitlement ledger entries, and audit records are not routine hard-delete candidates.

## 12. Backup and restore rules

Backup is a release gate, not a future nice-to-have.

A backup package should carry at least:

- schema version,
- app version,
- creation timestamp,
- checksum,
- encryption metadata,
- attachment manifest if attachments exist.

Restore must:

1. validate in a temporary location,
2. verify checksum and schema compatibility,
3. preserve the current database if validation fails,
4. create a safety snapshot before replacement,
5. atomically replace the live state,
6. rebuild derived caches and scheduled reminders afterward.

## 13. Security and logging

- Never log raw SMS text, account identifiers, private notes, or sensitive financial values unless absolutely required for a controlled local debug build.
- Secrets/keys belong in secure platform storage.
- Sensitive exports require explicit user action and privacy warning.
- App lock/biometric protection is part of release hardening for sensitive data.
- App-lock protection must cover the root navigation stack, including modal and pushed routes, without discarding form state. Setting changes require fresh device authentication and successful persistence before changing the effective setting. Background transitions must invalidate in-flight authentication results; failures must not silently disable protection. Device-authenticator absence is not permission to introduce a recovery bypass. Native authentication/lifecycle and recents privacy require independent device evidence; Flutter tests alone do not prove these release gates.
- Do not add telemetry or crash reporting that uploads personal data without a deliberate privacy review.

## 14. Coding conventions for vibe coding

These conventions operationalize the roadmap and exist to keep AI-generated changes reviewable:

- Prefer small, single-purpose classes/functions.
- Use explicit domain types/value objects for IDs, money, dates/time semantics, statuses, and policy concepts where ambiguity would create bugs.
- Prefer pure functions for calculation-heavy logic: recurrence, status derivation, entitlement folding, money math, reconciliation.
- Avoid “god services”. Split commands/use cases by behavior.
- No magic status strings in business logic.
- Do not duplicate domain rules in UI.
- Do not add a package/dependency just to save a few lines. If a new dependency is materially useful, explain why and record it in the task report/ADR.
- Do not reformat unrelated files during a focused task.
- Do not perform opportunistic large refactors unless the current task requires them.
- Public APIs and persisted schemas require more caution than private implementation details.

## 15. Required test strategy

At minimum, each completed feature must include relevant tests at the lowest effective layer.

Derive expected behavior from approved product acceptance criteria, not from the implementation under test. Explicitly challenge assumptions about display versus recurrence calendars, currency/storage units, termination and generation horizons, correction versus deletion, and commit versus platform-delivery outcomes where relevant. A test that reproduces an implementation assumption is not independent evidence of product correctness.

Match evidence to the claim: domain tests prove calculations; production database round-trips and cold reopen prove durability; route-level widget journeys prove navigation and refresh behavior; isolated native/device checks prove platform behavior. For scale or layout claims, use realistic data volumes, a stated reference-device performance budget, narrow screens and large text as applicable. Passing test counts or a successful build do not substitute for missing journey or native evidence.

Significant defect fixes must add regression coverage at the lowest effective layer and identify which acceptance criterion or missing check allowed the defect to escape. Keep this process note brief and actionable; do not expand the fix into unrelated refactoring.

- Domain unit tests: state machines, recurrence, session policy, entitlement folding, money math, reconciliation.
- Repository/database tests: constraints, transactions, migrations, indexes where meaningful.
- Scenario tests: language/music/swimming classes, monthly bill, bank↔wallet transfer, partial payment, restore.
- Platform integration: notifications, backup file operations, secure storage.
- UI flow tests only where they protect a critical user journey.

Important invariants to continuously test:

- Rebuilt account balance == cached balance, if a cache exists.
- Rebuilt remaining entitlement == cached remaining entitlement, if a cache exists.
- Match allocation never exceeds allowed transaction allocation unless an explicit policy allows it.
- No active reminder points to a completed/cancelled occurrence.
- Future occurrences do not use an expired schedule version after its effective boundary.
- Restore produces the same logical state even when platform-specific notification IDs differ.

## 16. Definition of Done for every task

A task is not done merely because the UI works.

Before marking a task complete, verify:

- Scope in the task prompt is fully implemented.
- No out-of-scope feature was added.
- Domain invariants are preserved.
- Relevant tests are added and passing.
- Database changes include migration/tests.
- Historical behavior is preserved.
- Backup/restore impact has been considered for persisted changes.
- Errors and empty states are handled where relevant.
- No sensitive data is newly logged.
- Code is formatted/analyzed according to repository tooling.
- Documentation/ADR is updated if a durable architecture decision was made.
- The acceptance contract in Section 17 is satisfied by evidence for the actual entry path and affected consumers, not only isolated components.
- Implementation status, verification status, missing evidence and release blockers are reported separately using the PRD readiness definitions.
- Material open gaps have an owner, next action and explicit exposure/release decision in the existing verification record or PR; documentation alone does not make an incomplete capability ready.

A completed infrastructure task is not a completed user capability. Required failed or unexecuted acceptance checks prevent claiming the affected capability ready for release. Review and release acceptance follow [the development workflow](docs/development-workflow.md); CI health and product readiness are separate gates.

## 17. How an AI coding agent must work

For every prompt:

1. Read this file and the task-specific prompt; also read `docs/product/PRD.md` for product behavior changes and `docs/DESIGN_SYSTEM.md` before meaningful UI/design-system work.
2. Inspect the existing repository before proposing structure.
3. Before a meaningful behavior change, record the concise acceptance contract below and trace the existing user path; then state the minimum implementation plan and keep the code change focused.
4. Reuse existing conventions and dependencies.
5. Implement only the current task and prerequisites explicitly allowed by the prompt.
6. Add tests before or alongside business logic.
7. Run the relevant test/analyzer commands available in the repository.
8. Do not “fix” unrelated code.
9. If a required architectural decision is missing, create a small ADR or clearly stop at an interface/seam rather than inventing a hidden irreversible choice.
10. End with a concise report containing:
   - files changed,
   - domain decisions made,
   - migrations/dependencies added,
   - tests run and result,
   - known limitations / next task,
   - acceptance evidence, unexecuted checks and release-blocking gaps, separately from implemented scope.

### Release-notes maintenance

Before preparing or changing a release build, update `releaseNotesCatalog` in `lib/features/release_notes/data/release_notes_catalog.dart` for the exact `version+buildNumber` being shipped. Write concise, user-visible Persian notes for changes actually included in that release; do not generate or infer notes from a diff, commit messages, issue text, or prior plans. Keep older entries so installations that have not opened the app can still see their matching release notes. Do not bump the package version merely to add or edit notes.

Update the focused release-notes tests whenever catalog behavior or the release entry changes, then run `flutter test test/features/release_notes test/widget/release_notes_dialog_test.dart` and run `flutter analyze`. Confirm the configured release identity matches `pubspec.yaml` and the platform build arguments. An empty or mismatched entry intentionally shows no report; resolve that before shipping rather than weakening the exact-match guard.

### Acceptance contract and bounded delivery

For meaningful feature or behavior changes, put a short acceptance contract in the task/PR or existing feature verification document before implementation. It must state:

- the user outcome, actual entry route and prerequisites (including permissions/accounts when relevant);
- observable success criteria, failure/cancellation/retry behavior and correction/Undo where applicable;
- durable state and restart, migration, backup/restore or platform implications where applicable;
- affected downstream surfaces, explicit scope/non-goals and evidence required for acceptance.

Trace **user action → application command → domain rule → durable write → UI refresh → related consumers** before changing that path. Deliver the smallest complete vertical slice within approved scope; narrow the capability, not its required error, durability or confirmation guarantees. Explicitly scoped infrastructure work is allowed but must be labeled foundation, not user-ready. Do not broaden a task to close every existing gap; identify unmet prerequisites and stop or report partial status when completion requires an unapproved decision.

Acceptance review must be separate from implementation and compare the contract with observable evidence, including plausible counterexamples, rather than repeat the agent's completion claim. An agent's self-review is useful but is not independent release sign-off; missing independent review must be reported. The workflow defines the review/evidence record without requiring duplicated feature documentation.

Apply this proportionally: typo-only/documentation-only changes need consistency/link/diff checks, not artificial device journeys; behavior-neutral refactors need relevant regression evidence. This exception does not waive any applicable existing data-integrity or native release gate.

## 18. Explicitly prohibited shortcuts

Do not:

- make cloud connectivity required for core flows,
- call cloud LLM APIs from core features,
- put persistence logic directly in widgets,
- directly edit cached balance/remaining-session values as source of truth,
- use `double`/`float` for money,
- treat internal transfers as expense/income,
- hard-delete historical records to simplify code,
- regenerate history after recurrence changes,
- silently consume a session on provider cancellation,
- silently modify financial matches or historical outcomes,
- skip migration tests for persisted schema changes,
- store date-only values as midnight UTC and assume equivalence,
- merge multiple milestones into one giant AI-generated change unless explicitly requested.

## 19. Source-of-truth hierarchy

When instructions conflict, use this order:

1. Explicit approved ADR / latest approved product decision.
2. `docs/product/PRD.md` for product scope, user-visible behavior, acceptance criteria, release priorities, and non-goals.
3. `AGENTS.md` for implementation constraints, architecture rules, data-integrity rules, testing expectations, and agent workflow.
4. `docs/ARCHITECTURE_AND_DOMAIN_RULES.md` for deeper architecture/domain detail that does not contradict items above.
5. Current milestone/task prompt, provided it stays within approved product scope and architecture.
6. Existing implementation conventions.

Interpretation rules:

- `docs/product/PRD.md` owns **what/why**; `AGENTS.md` owns **how/safeguards**.
- A task prompt may narrow scope but must not silently weaken a PRD acceptance criterion or an AGENTS data-integrity rule.
- When `docs/product/PRD.md` changes product behavior, update `AGENTS.md` in the same change if implementation rules are affected.
- When `AGENTS.md` introduces a durable product-visible constraint, verify whether `PRD.md` also needs an update.
- If there is still a conflict, preserve user data/history, prefer the least irreversible option, and require an explicit ADR/product decision before shipping behavior that changes semantics.

For presentation and visual-design decisions, use this additional order, subject to the product and engineering hierarchy above:

1. Product/domain requirements and established product behavior in `docs/product/PRD.md`.
2. Design governance in `AGENTS.md`.
3. The visual specification in `docs/DESIGN_SYSTEM.md`.
4. Shared PlanAct `ThemeData`, `ColorScheme`, `ThemeExtension`s or equivalent tokens.
5. Shared PlanAct components.
6. Feature-local composition.
7. One-off local styling, only when genuinely unavoidable and documented.

Feature widgets must not silently override a shared visual rule. If current implementation and the visual specification disagree, determine whether the implementation predates the current shared contract; follow the shared contract unless that would break product behavior, and record an intentional exception. Do not treat a current implementation detail as approval to create further visual variants.

## 20. PRD ↔ AGENTS consistency contract

`docs/product/PRD.md` and `AGENTS.md` are complementary and must evolve together.

Before completing a feature that changes product behavior, verify all of the following:

- Every applicable PRD acceptance criterion has an implementation path.
- No implementation rule contradicts the PRD's product semantics.
- A database/schema change has persistence, migration, restart, backup/restore, and test implications reviewed.
- A new user-visible default is documented in the PRD and represented explicitly in the domain model.
- A new archive/delete/status semantic is consistent across PRD, domain rules, UI language, and history behavior.
- A new recurrence or scheduling behavior specifies both recurrence frequency/pattern and termination/versioning semantics.
- A feature is not marked implemented merely because schema or UI exists; the complete product path must be wired.

If a PRD requirement is intentionally deferred, the implementation/report must label it as partial rather than implemented.


## Production State and Persistence

Production behavior must never depend on transient in-memory state when that state is expected to survive application restart.

Any domain information that affects future user-visible behavior must have a durable source of truth.

Examples include, where applicable:

* commitment scheduling
* recurrence configuration
* user-modified occurrence state
* financial records
* archive state
* automation configuration
* other user-created durable data

In-memory repositories are acceptable only for:

* tests
* fixtures
* isolated previews
* explicitly temporary state

Presentation-layer caches, maps, providers, controllers, or widget state must never become the authoritative source of durable domain information.

After a cold restart, the application must be able to reconstruct the same user-visible state from persistent domain data.

---

## No Hidden Semantic Defaults

Never silently invent meaningful user data.

Do not automatically assign important values such as:

* time
* date
* amount
* recurrence
* status
* category
* reminder
* destructive behavior

unless the product explicitly defines that value as a visible and documented default.

If the user has not selected a time, do not silently convert that absence into an arbitrary time such as `09:00`.

Defaults that affect behavior must be:

* explicitly defined
* consistent
* visible or understandable to the user
* represented correctly in the domain model

Absence of a value and a default value are not interchangeable unless the domain explicitly defines them as equivalent.

---

## Semantic UI Correctness

Visual language must always match the actual domain action.

Icons, labels, colors, animations, confirmations, and feedback must communicate the same semantic operation.

Examples:

* Archive must use archive semantics, not delete semantics.
* Delete styling must only represent actual deletion.
* A reversible action should offer Undo where appropriate.
* Irreversible actions require stronger confirmation.
* Navigation arrows and directional controls must follow the same RTL convention across the application.

Do not use a destructive visual style for a non-destructive action.

Callback, method, and component names should also reflect the real semantic action.

Prefer `onArchive` over `onDelete` when the operation archives an item.

---

## Archived and Historical Data

Archived domain objects must have explicitly defined behavior.

For every feature involving archival, verify:

* whether archived objects appear in Today
* whether they appear in Calendar
* whether they contribute to Attention
* whether they appear in search/history
* whether they can be restored
* whether their historical occurrences remain visible

Do not allow each screen to independently invent archive behavior.

Archive semantics belong in the domain/application layer.

---

## User Action Feedback

Every meaningful user action must produce appropriate feedback.

For each action, consider applicable states:

* idle
* pressed
* loading
* success
* failure
* disabled
* undo/recovery

Async actions must not fail silently.

Errors must be:

* visible
* understandable
* actionable where possible
* written in natural Persian for user-facing UI

Do not swallow exceptions simply to keep the UI responsive.

Technical error details may be logged, but user-facing feedback must remain human-readable.

---

## Core Journey Quality

Critical product journeys must be treated as complete flows rather than independent screens.

For PlanAct, interactions such as:

Create
→ schedule
→ display
→ change status
→ undo
→ archive
→ undo

must remain semantically and visually coherent from beginning to end.

When modifying any step in a critical journey, check the effects on all downstream screens and states.

Do not optimize a single screen at the expense of flow consistency.

---

## Today Screen Semantics

The Today screen is a primary decision surface, not merely a list of today's records.

Its sections must be derived from real application/domain state.

Sections such as:

* Today
* Attention
* Next

must not remain placeholder UI once corresponding domain information exists.

The classification of an item into Today, Attention, Next, archived, completed, overdue, or other states must be centralized and testable.

Avoid duplicating classification rules inside widgets.

---

## Brand Identity

PlanAct must remain recognizably PlanAct rather than looking like an unbranded Flutter/Material sample. Derive its visual personality from the actual brand assets and the product's calm, trustworthy, organized, focused, modern, approachable, financially credible, action-oriented, low-noise, Persian-first character. The identity should be expressed consistently through color families, surface hierarchy, selected and interaction states, Persian typography, shape, icon treatment, motion, and visual hierarchy—not by repeatedly placing the logo on screens.

Use the logo primarily in appropriate brand moments such as the launcher, startup/splash, About, and deliberately chosen root-branding moments. Do not add it to every AppBar or use decorative logo repetition as a substitute for a coherent visual system. Material 3 remains the interaction and component foundation; it is not PlanAct's brand identity.

Before proposing a foundational palette or identity change, inspect the actual app icon/launcher assets and current theme implementation; do not infer palette values from this guidance alone.

## Approved personal occasion icon identity (2026-12-13)

Personal occasion icons use stable type identity: birthday amber, wedding rose, acquaintance violet, death anniversary muted blue-grey and other blue. This supersedes the shared secondary-container icon treatment only for personal occasions. Centralize brightness-specific foreground/container pairs and reuse existing identity families; preserve glyphs and localized semantics. Apply consistently to Today/upcoming, Month/Week cards, search, compact Month markers, the type selector and existing details. Keep ordinary text, actions, geometry and all command/durability contracts unchanged. Identity is not status and does not vary by theme preset. No schema, dependency, stored data or seasonal-launcher change is authorized. See docs/verification/PERSONAL_OCCASIONS_VERIFICATION.md for local evidence and open device/independent gates.

## Approved theme presets (2026-11-09)

Settings offers four coordinated palettes (original PlanAct default, blue, purple,
warm earth), each with light/dark variants independent of display mode. Keep palette
roles centralized; do not recolor domain identity/status roles or native launcher,
splash and alarm surfaces. Persist the stable preset metadata before changing the
effective root theme; retain the prior palette on failure with Persian retry
feedback. Missing/unknown keys use the original palette without rewriting history.
See docs/THEME_PRESETS_VERIFICATION.md for evidence and independent/device gates.

## Design System First

`docs/DESIGN_SYSTEM.md` is the authoritative concrete visual specification; `AGENTS.md` governs how that specification is maintained. Before adding or changing a recurring color, text style, radius, spacing, shadow/elevation, animation timing, or component pattern, inspect the specification, current theme/tokens, and shared components.

Repeated visual decisions MUST be centralized in the existing `ThemeData`, `ColorScheme`, `TextTheme`, component themes, PlanAct tokens (including a `ThemeExtension` or equivalent where semantic roles require it), or shared components. Reuse a fitting semantic role. If multiple surfaces need a missing role, extend the shared system rather than creating feature-local alternatives. Feature presentation code must not become a second design system, and local styles must not silently override shared rules.

Centralize design decisions, not every geometry literal. Component-specific geometry may remain local when it is genuinely unique; recurring visual values and patterns may not. A one-off style is acceptable only when it is necessary for a specific surface, does not conflict with shared semantics, and its reason and scope are documented. Avoid both copy-pasted local UI and universal widgets with sprawling APIs.

App-wide visual consistency is required; app-wide architectural rewriting is not. Apply changes proportionally: a small isolated behavior or UI adjustment does not require redesigning the app, while a shared design-system change or broad visual refactor requires reviewing all affected surfaces and updating any equivalent surfaces that would otherwise be left in a knowingly incompatible visual language.

## Brand Colors and Semantic Colors

Keep brand hierarchy and business/status meaning distinct. Material brand roles such as primary, secondary, tertiary, their containers, surfaces, and outlines establish product hierarchy. Success, warning, danger/error, information, attention, overdue, paused, archived, and disabled are semantic roles. Do not map a Material brand role to a business state merely because its color looks convenient (for example, `tertiary == success` or `error == overdue`); a role may serve both purposes only when the meaning is deliberately defined, semantically correct, and documented.

Use `ColorScheme` for Material brand and surface roles and the existing PlanAct semantic-color mechanism (currently `PlanActColors`, or an architecture-aligned `ThemeExtension` if needed) for non-Material statuses. Semantic foreground/container pairings and contrast must be defined for each brightness; do not assume a Light value is valid in Dark. Never communicate a status by color alone. Official external brand colors are limited exceptions for representing that external entity, not substitutes for PlanAct brand or status colors.

## Material 3 and Theme Parity

Use Material 3 components and interaction conventions. When a shared PlanAct theme role or component treatment exists, do not leave recurring components at framework defaults or compensate with extensive screen-local styling. Prefer theme-level configuration for recurring Material components.

Light and Dark are both intentional designs. A design-system change is incomplete until both have been reviewed; Dark must not be produced by mechanically inverting Light. Check text and icon contrast, surface levels, outlines, selected and disabled states, semantic colors, chips/badges, navigation, dialogs, and sheets. PlanAct's identity and status meanings must remain recognizable in both themes.

## App-Wide Visual Coverage

For a broad visual redesign or shared design-system change, create or update a concise coverage inventory of applicable user-visible surfaces. Depending on what exists or is affected, include the root shell/navigation, Today, Calendar, Quick Add, Quick Capture, Commitment Details, Finance, Inbox, More, Settings, About, App Lock, startup/splash, dialogs, bottom sheets, forms, date pickers, and loading/empty/error/other state views. Mark each applicable surface as **Compliant**, **Migrated**, or **Intentionally Unchanged**, with a short reason for the latter. No applicable surface may remain **Not Reviewed** for work claiming app-wide visual consistency.

The inventory is proportional to scope: a tiny isolated change does not require a full-app audit. A shared component change must include its known consumers; a broad refactor must consider the full applicable inventory. Do not knowingly leave equivalent screens visually stale after changing their shared pattern.

---

## Typography

PlanAct is Persian-first.

Typography must therefore be intentionally designed for Persian readability.

Text hierarchy must be semantic and reusable.

Before meaningful UI work, follow the font strategy and semantic roles in `docs/DESIGN_SYSTEM.md`; prioritize Persian readability and line height, correct shaping, mixed Persian/Latin content, Persian digits where appropriate, and legible numeric/money content. Reuse semantic theme typography and locale-aware formatters; do not invent feature-local font families, arbitrary font sizes/weights, or scattered digit replacements.

Typography should distinguish roles such as:

* screen title
* section title
* primary content
* secondary content
* metadata
* label
* action
* amount/status where applicable

RTL, text scaling, and mixed Persian/Latin content must remain usable.

---

## Semantic Colors

Use the brand/status separation in **Brand Colors and Semantic Colors** and the role definitions in `docs/DESIGN_SYSTEM.md`. Keep meaning consistent across surfaces and define appropriate Light and Dark values. Do not introduce arbitrary feature-local colors or communicate status by color alone.

---

## Motion System

Motion is part of the interaction system.

Animation must communicate:

* state change
* continuity
* hierarchy
* insertion/removal
* expansion/collapse
* success/failure
* navigation context

Do not add animation purely for decoration.

Animation durations and curves must come from centralized PlanAct motion tokens.

Prefer lightweight implicit Flutter animations for simple transitions, including where appropriate:

* `AnimatedSize`
* `AnimatedSwitcher`
* `AnimatedContainer`
* `AnimatedOpacity`

Use explicit animation controllers only when the interaction requires them.

Avoid independently invented animation durations inside feature widgets.

---

## Progressive Disclosure

The user-approved 2026-10-13 commitment creation path is one form with title and scheduling visible, optional sections expanded in place, and an editable live summary. Preserve existing application-command/persistence and refresh paths, explicit date/time selection, separate schedule count and entitlement credit, retry retention and cancellation without writes. Do not add schedule modes or semantic defaults as part of this presentation change. See docs/UI_MIGRATION_VERIFICATION.md for scoped acceptance evidence and remaining device/independent gates.

Complex forms should reveal optional complexity progressively.

Do not overwhelm users with all configuration fields at once when they are not required.

Expanded and collapsed states should maintain:

* visual continuity
* keyboard behavior
* focus
* scroll position where practical

Related controls should be visually and semantically grouped.

For example, recurrence configuration should behave as one coherent section rather than unrelated fields scattered through the form.

---

## UI State Completeness

A screen or component is not complete when only the happy path works.

Consider all applicable states:

* initial
* content
* empty
* partial
* loading
* refreshing
* saving
* success
* error
* disabled
* archived

Do not introduce placeholder sections when real domain data is already available.

Do not leave async operations without a defined loading and failure experience.

---

## Accessibility

Visual polish must not reduce usability.

Always verify:

* adequate touch targets
* readable contrast
* text scaling
* RTL behavior
* semantic labels
* icon-only button descriptions
* keyboard/focus behavior where applicable
* status communication beyond color

Do not make interactive elements artificially small for visual compactness.

For visual and interaction expectations, use the measurable requirements in `docs/DESIGN_SYSTEM.md`, including its minimum touch target and contrast guidance. Do not fix overflow by shrinking text or disabling text scaling. The user-approved 2026-10-11 dense-calendar exception applies to Calendar Month and the shared modal date picker when seven 48dp columns cannot fit: keep all seven RTL columns visible without horizontal scrolling, at least 48dp target height, non-overlapping hit regions, full Persian semantics and text-scale-aware height. Use distinct compact weekday labels with full-name semantics when needed. Picker day taps stage selection; explicit confirmation returns the date, with overlapping holiday reasons below the grid and expandable provenance. Other controls and Week retain standard targets. Visual icon size is not hit-target size; do not inflate each day with independent information controls.

---

## RTL Consistency

RTL behavior must be intentional and consistent across the entire application.

Use directional Flutter APIs where appropriate.

Do not manually reverse layouts as a substitute for correct RTL support.

Directional icons, including:

* previous/next
* forward/back
* expand/collapse
* navigation

must use a single consistent semantic convention throughout PlanAct.

When introducing a new directional interaction, compare it with existing PlanAct conventions before implementation.

---

## Changes to Shared UI

User-approved 2026-10-14 interaction consistency: Month and every shared date-picker consumer reuse the same grid-only horizontal month gesture (physical right next, left previous, 48dp threshold); picker selection remains staged until confirmation. Calendar Month/Week share header composition with Today anchored at RTL start and Week-only date selection following with natural wrapping. Quick Add has one persistent measured host above root navigation across all tabs, preserving Finance last-row access without tab-driven FAB entrance/exit. Timeline and History remain separate menu entries using one draggable bottom-sheet pattern, initially medium and expandable in the same route to safe full height, with pinned title, accessible expand/collapse/close, coordinated list scrolling and preserved extent/offset on return from existing Details. Refresh after existing commands must update the retained sheet; browsing has no durable effects. See docs/UI_MIGRATION_VERIFICATION.md for bounded coverage and outstanding independent/device acceptance.

Before creating a new visual component:

1. Search existing shared components, themes, and tokens for an equivalent pattern.
2. Reuse it if suitable.
3. Improve the shared implementation when that is the appropriate way to preserve consistency.
4. Create a new abstraction only when it represents a recurring product pattern not served by existing components.

Keep shared component APIs small and semantic; avoid near-duplicates in feature folders and avoid giant universal widgets with many unrelated options. If changing a shared component affects other presentation surfaces, inspect and update those consumers as required by the app-wide coverage rule. Do not perform an unrelated architecture rewrite as a visual-consistency exercise.

---

## Required Validation for Feature Changes

For any meaningful feature or UI change, check:

1. Does the state survive restart if it should?
2. Is the domain still the source of truth?
3. Are there hidden semantic defaults?
4. Does the visual language match the actual action?
5. Are RTL semantics correct?
6. Are loading/error/empty states handled?
7. Is Undo or confirmation required?
8. Does the implementation reuse the design system?
9. Are new arbitrary design values being introduced?
10. Does the change affect another part of the core user journey?
11. Are relevant tests present?
12. Does the change follow `docs/DESIGN_SYSTEM.md` and reuse the current PlanAct design system?
13. Is it visually aligned with related surfaces, including affected shared-component consumers?
14. Did it introduce recurring raw visual values or near-duplicate patterns that belong in shared tokens/components?
15. Does it work intentionally in both Light and Dark?
16. Are RTL semantics, Persian typography, text scaling, touch targets, contrast, and color-independent status cues usable?
17. Are applicable loading, error, empty, saving, and disabled states coherent?
18. Is any visual exception genuinely necessary, scoped, and documented?

A change should not be considered complete until applicable items are addressed.

For broad visual/design-system tasks, also complete the app-wide visual coverage inventory above; no applicable surface may remain unreviewed. Do not claim app-wide consistency based only on the edited screen.

---

## Testing Expectations

Changes affecting persistence must include restart/reinitialization tests where practical.

Changes affecting domain classification must include unit tests.

Changes affecting critical UI interactions should include widget tests where practical.

Tests must validate behavior, not merely implementation details.

In-memory tests are not sufficient proof of persistence behavior.

After meaningful code changes run:

* `dart format`
* `flutter analyze`
* relevant unit tests
* relevant widget/integration tests

Do not report a task as complete when analysis or relevant tests fail.


## SMS bounded consent safeguards

SMS permission is not import consent. User-approved 2026-11-08 unified setup has
explicitly unselected 7-day/30-day/from-now choices and independent initially-off
automatic ingestion. Capture Start synchronously at the user action before any
async work; transactionally compare fresh state and store history/manual/automatic
consent before provider reads. Keep the durable manual boundary/progress separate
from history and automatic state. Setup feedback counts newly staged suggestions
across both setup scans once, including their shared boundary.
The always-visible manual button and Inbox pull invoke the same manual command,
even with automatic off. This supersedes 2026-10-14 automatic-only Inbox refresh;
startup/resume/broadcast and Today refresh remain automatic-only. Historical import
and Resume are explicit actions, never refresh effects. Legacy manual checks inherit
a valid historical new-only window, otherwise a valid automatic new-only window;
range-only consent requires explicit activation from now. Preserve existing manual
windows, enabled automatic boundaries/progress and resolved decisions. Automatic
off/on must not move the manual boundary; re-enabling starts a fresh automatic one.
Source queries bound dates and page in stable timestamp/row-ID order off the native
UI thread. Persist fixed horizons and resumable progress; checkpoint only safely
handled rows/pages and replay idempotently. Consent/progress must survive restart
and personal backup/restore. Revoked permission prevents reads, never prompts
silently, and must not hide other Today content. No permanent service or financial
auto-save is authorized. Distinct provider SMS row IDs remain distinct even with
identical bodies; replay preserves the existing suggestion and decision.
The additive manual key in the existing metadata store needs no schema migration or
dependency; this does not establish older-writer safety. Cold reopen and redacted
SQLite snapshots are not full export/restore/in-flight rebind evidence. Populated
filter/page/selection/scroll retention and concurrent history/manual overlap are not
specifically established. Native permission/provider/lifecycle, delayed insertion,
screen-reader/performance and final independent acceptance remain open; see
[ADR 0021](docs/adr/0021-opt-in-new-sms-sync.md) and
[SMS verification](docs/SMS_VERIFICATION.md). Local passing tests are not release sign-off.

## Inbox review safeguards

Unconfirmed suggestions may be explicitly rejected and reopened for review;
confirmed suggestions require the existing Finance correction/reversal path,
never Inbox deletion or recovery. Production review commands compare fresh durable
status and monotonic per-item revision transactionally and append decision history.
Recovery reopens the same draft without restoring expired raw SMS or reversing any
ledger entry. Rescan preserves the latest decision. Versioned per-item metadata in
schema_metadata preserves parser bank/direction/quality, receipt evidence and date
origin through personal backup; missing legacy metadata means unknown, not inferred
values or rewritten dates. Receipt fallback dates must be visibly proposed before
financial confirmation. Review pending/error/retry belongs to the item, not a global
queue lock; refresh must retain browsing/form context and discard stale results.
Original SMS extraction is immutable and separate from reviewed snapshots, including
partial source date/time, amount/unit, balance and transfer evidence. Explicit edits
append complete reviewed snapshots; confirmation validates fresh durable exact IRR
amount/unit consistency transactionally. Missing date/time must not become extracted
midnight or receipt evidence; receipt/unknown timestamps require visible explicit
acknowledgement, and timestamp corrections retain reviewer provenance. Original
transfer evidence blocks income/expense writes even after direction edits; guide the
user to Finance transfer instead. Additive metadata and appended enum values are not
proof of semantic downgrade safety; older binaries must not be approved to write these
new drafts without compatibility acceptance. See [SMS verification](docs/SMS_VERIFICATION.md).

## Offline Iranian holiday safeguards

Holiday lookup must use versioned, traceable offline data and explicitly distinguish weekly weekends, official fixed/variable holidays, and scoped special closures. Preserve overlapping reasons. Published Iranian lunar dates must not be replaced by an approximate Islamic conversion. Incomplete annual coverage must be visible; missing markers are not evidence of a working day. Special closure inputs require a durable versioned source, not authoritative transient widget state. Holiday refreshes must not silently mutate occurrences, reminders, entitlement or financial history. Bundled 1405 and 1406 coverage is checked against all twelve time.ir published months for each year; do not describe that secondary source as independent verification of the official PDF. Safar-end reasons apply only to the published final day, never every holiday in Safar. Coverage from 1407 onward and actual special closure datasets still require explicit source review, as recorded in docs/IRANIAN_HOLIDAYS_VERIFICATION.md.

## Schedule/actual checkpoint safeguards

Priorities 6 and 7 are partial as recorded in docs/SCHEDULE_ACTUAL_VERIFICATION.md. Explicit reopening appends a result, preserves earlier history, and restores an actionable scheduled/rescheduled occurrence; it must not be described as an exact prior-status, financial, or entitlement reversal. Persisted outcome enum indices must remain stable. Date/time editing must reject unsupported recurrence/termination semantics rather than silently changing session counts or recurrence phase. Full intermediate schedule audit, version-safe generation, durable concurrency revisions, and interrupted reminder reopening remain required gates, not waived requirements.

## Transactional/platform consistency

Domain commits and external platform delivery are separate outcomes. Do not report a committed creation or occurrence mutation as wholly failed because subsequent reminder synchronization failed. Persist replacement reminder intent transactionally before platform cancellation/scheduling; reconcile from durable rules and occurrences without destroying delivery, snooze or cancellation history. CommandGate admission is not general command serialization. The Priority 5 checkpoint and unresolved same-time restore/concurrency/native gates are recorded in docs/TRANSACTIONAL_PLATFORM_VERIFICATION.md.

## Production backup verification status

The production adapter decisions and unresolved release gates are recorded in docs/adr/0013-production-backup-restore.md, docs/adr/0018-independent-recovery-key-backups.md and the PRD implementation-status note. Each new production export must generate a fresh independent CSPRNG 256-bit recovery key using the existing reputable cryptography library, display Persian separate-storage and unrecoverable-loss warnings, and require acknowledgement in that export before saving. Never log or persist the recovery key or write a plaintext sidecar. Format 2 restores offline with file plus user key, without old installation data. Legacy format 1 stays installation-key-only with explicit compatibility warning; do not silently rewrite it or provision a replacement key on import. Do not claim device-loss readiness without isolated fresh-install native evidence and independent acceptance review. Do not weaken isolated schema validation to bypass migrated-schema incompatibility without tested compatibility rules. Backup integration must prove in-flight command exclusion, repository/listener rebind, full logical-state preservation, and isolated native platform behavior before release.

## Independent holiday package safeguards

Annual packages use explicit first-publisher fingerprint approval and pinned Ed25519 signer continuity; a valid signature is not evidence of official source accuracy or factual completeness. Keep source review separate from structural coverage validation. Preserve old data on rejection or transactional failure, never reset trust silently, and never mutate personal history on reference-data imports. Public package storage is outside personal backup/restore; retain original packages. See docs/adr/0014-independent-holiday-packages.md.

User-approved 2026-10-14 data separation: bundled and imported holidays share the v1 annual payload and one pure-domain validator. Reviewed year files and their explicit catalog are reference data; generated Dart is a reproducible packaging artifact that preserves synchronous offline consumers, never a second editable source. Coverage is exact membership, not a continuous min/max assumption. Show effective per-year origin, revision and source in More; preserve explicitly approved import priority. Annual preparation accepts year/revision and validates Jalali leap lengths without forecasting lunar dates. Existing signed v1 packages, trust and public-store schema remain compatible. See the acceptance/evidence record in docs/IRANIAN_HOLIDAYS_VERIFICATION.md.

## Calendar Week safeguards

User-approved 2026-10-14 Calendar navigation: label the current-date action «امروز» in both modes and preserve the mode. Expose «رفتن به تاریخ» only in Week, grouped beside Today with wrapping at insufficient width/text scale. Month day selection updates the full list below the grid without forced scrolling; remove the separate day-list shortcut and retain ordinary vertical access. These are presentation-only changes; preserve bounded read-only loading and existing details/history/reminder semantics. See docs/MONTH_CALENDAR_VERIFICATION.md.

The month fit-to-screen touch-width exception applies only to Month, never Week. The user-approved 2026-10-07 Week redesign supersedes horizontal phone scrolling: use a single vertical Saturday–Friday agenda with pinned day headings, readable wrapping rows, the shared commitment identity marker, actual status text/icons and standard 48dp targets. No phone horizontal day scrolling or blank 24-hour grid. Open the current week at today with earlier days accessible above; other weeks start Saturday. Keep compact empty days, whole-week empty/add, loading/retry, holidays/overlapping reasons/incomplete coverage and existing navigation/details/reminder flows. Retain the timeline automatically only when actual available width accommodates all seven readable day/lane columns at the current text scale; otherwise use the agenda, without new settings. Recorded LocalDate occurrences are all-day; recorded DateTime occurrences are point starts. Equal starts do not prove conflicts. Do not fabricate ends/durations or persist visual card footprints. Optional explicit interval/midnight layout inputs are pure synthetic seams, not parallel event storage. Identity palette colors remain independent of actual status text/icons. Bounded durable Week reads must respect local/date/instant serialization, preserve every historical status, and never generate or mutate schedules. Existing Today eager plan reads are not eliminated by this scoped Calendar change.

## Iranian currency presentation safeguards

Canonical new Iranian monetary data uses integer IRR. Rial/toman is a durable display/input preference (rial by default), not a currency migration or FX operation. Shared exact signed integer conversion must preserve tenth-toman remainders and reject excess precision/overflow without rounding. Root preference propagation covers pushed and modal routes; manual forms pin an explicitly labelled unit until closed. Failed preference writes retain the previous effective unit. Legacy/non-IRR amounts and currency identifiers must not be silently converted. SMS extraction evidence is independent of Settings; unresolved drafts cannot enter the ledger without user acceptance of a visible unit. For unresolved evidence only, Confirm/Edit proposes the app preference visibly, pinned on opening and overridable; final confirmation accepts the displayed unit without an Edit detour. Fresh transactional writer admission and revision checks must precede selection, with exact conversion, reviewed snapshot/evidence and ledger write committed together. Opening/cancellation/failure must not persist a proposed unit. Detected/prior selected units and original extraction remain intact. Preference and accepted evidence must survive cold reopen and personal backup/restore. See [currency verification](docs/CURRENCY_UNIFICATION_VERIFICATION.md) for evidence and native/independent acceptance gates.


## Financial account metadata safeguards

Optional card/IR IBAN/account identifiers are validated strings normalized through the shared Persian digit formatter, preserving leading zeros; missing values never block otherwise valid creation. Bank and account type remain explicit, never inferred from names or arbitrary numbers. No PIN/CVV/password fields. Account metadata editing must compare original editable fields with fresh durable state transactionally, update only those fields, retain fresh status/currency and leave ledger/history/matches untouched. Archive/restore must not replay stale editable snapshots. Identifiers are masked by default in cards/forms and remasked on background; reveal and clipboard copy require explicit actions, with a separate clipboard privacy confirmation and Persian failure feedback. Masking is not encryption or clipboard control. Versioned account metadata must preserve legacy-empty defaults, cold reopen and strict backup compatibility; schema compatibility does not approve older writers. Native privacy and independent acceptance remain separate gates in [ACCOUNT verification](docs/ACCOUNT_BRAND_VERIFICATION.md).

## Approved Inbox tag confirmation (2026-11-08)

Optional Inbox tags are draft selections before final confirmation, never an automatic post-save editor. Commit the transaction, new reusable tags and memberships in the existing fresh-admitted SQLite transaction. Cancellation writes none; failed saving retains form/tag choices. Preserve Inbox evidence/revision/currency/account validation and the saved-ID relationship snackbar. Finance later editing remains explicit. See [tagging verification](docs/TAGGING_VERIFICATION.md).

## Automatic tag identity colors (2026-11-11)

All tag-name presentation must reuse the shared tag badge/summary and centralized identity color roles. Derive colors deterministically from the existing normalized label, independent of runtime hash, list order and theme preset; renaming derives the new name identity. Keep brightness-specific readable foreground/container pairs, textual identity and explicit selection semantics. This is a rebuildable presentation projection, not a new mutable source of truth or status color. Finite colors cannot guarantee unlimited perceptual uniqueness. See docs/TAGGING_VERIFICATION.md.

## Calendar visibility safeguards (2026-11-14)

Settings > Calendar persists versioned display-only choices before publishing them: commitments and notes default on, income/expense/own-account transfers default off. Apply to Month and Week. User-approved 2026-11-23: do not show a persistent filtered-display notice or replacement disclosure in Calendar; keep visibility controls in Settings and retain genuine load-error/retry feedback. Financial calendar rows read confirmed durable ledger entries at their persisted transaction time, never SMS receipt/confirmation time. Deduplicate grouped transfers, retain explicit reversed-history labels and keep actual payments distinct from commitment due dates. Hiding must not mutate money, matches, occurrences or reminders. Preserve metadata through restart and personal backup. Holidays remain independent. See docs/CALENDAR_VISIBILITY_VERIFICATION.md for bounded evidence and independent/device gates.

## Approved inline quick financial options (2026-11-16)

Quick Add income and expense reveal optional Jalali date/time inline in the same form, without tab navigation or draft loss. Expansion/collapse/cancellation must not write; one final command saves the transaction and draft tags atomically. Until explicitly selected, each date/time component resolves at final save, not form expansion. Collapsing retains selections with a visible summary; failed saving retains the complete draft. Account creation is outside this bounded repair because its existing independent write is incompatible with cancellation-without-writes. See docs/TAGGING_VERIFICATION.md.


## SMS detection notification checkpoint (2026-11-16)

Detection notifications are optional and independent from SMS consent. Amount disclosure is a separate preference; lockscreen copy must remain generic. Payloads are navigation hints only: re-read durable pending/edited status behind app lock and reuse Inbox review; never confirm or reject from a notification. Historical scans do not enqueue per-message alerts. Notification delivery failures must not fail SMS staging or hide other Today content. Versioned notification metadata uses the existing metadata store and must survive backup; platform identifiers are not portable truth. The current implementation is Partial: closed-app durable ingestion, temporal batching, unconditional lockscreen privacy, restore rebind and native/independent acceptance remain blockers in docs/SMS_VERIFICATION.md. Do not describe live receiver signals or successful Kotlin compilation as background capability acceptance.

## UI consistency checkpoint (2026-11-21)

Shared Flutter typography uses bundled Vazirmatn v33.003 (400/500/600/700), not system sans. Keep font selection centralized, ship the SIL OFL 1.1 license and About license registration, and preserve provenance in [font assets](assets/fonts/vazirmatn/README.md). These are offline assets, not a new package dependency; native launcher/splash/alarm surfaces remain unchanged.

Commitment Details initially presents metadata read-only; explicit Edit enables title, description, priority and identity color. Preserve draft retention/retry, discard confirmation and save-time guards. Read-only metadata must not disable independently persisted tags, checklist, progress, occurrence/reminder/financial/history or correction commands. Inbox keeps decision-critical amount, direction, date/unit uncertainty, account, warnings and actions visible; source/reviewed evidence expands without writes and retains masking. Shared state messages distinguish information, empty, success, warning and error; information/empty must not imply successful completion. Use page spacing tokens at ordinary page boundaries without flattening calendar, modal or security-specific geometry.

The [integration verification](docs/verification/UI_CONSISTENCY_VERIFICATION.md) separates source coverage, delegated test evidence and release acceptance. Source review and Windows widget tests do not establish Linux golden, real-device font/accessibility or independent release acceptance. No domain, schema, migration or dependency change is authorized by this presentation checkpoint.

## Approved Calendar card outcome progress (2026-11-29)

Month selected-day cards reuse the shared outcome chart inside explicit details disclosure. Project current outcomes for the exact recorded or preview occurrence cycle, never another active cycle or an as-of-day reconstruction. Require a durable explicit schedule count; keep completed, cancelled, skipped and remaining distinct. Read cycle batches through a coherent gated durable snapshot without full Details, reminders or settlement reads per card. Label multiple cycles by start date, retain expanded disclosure across refresh, isolate progress retry from Calendar loading and discard stale responses. Browsing writes nothing; no payment chart, schema or dependency change. See docs/verification/CALENDAR_CARD_PROGRESS_VERIFICATION.md for bounded evidence and independent/device gates.
