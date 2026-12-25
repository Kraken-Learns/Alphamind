# Engineering readiness roadmap

This is the execution backlog for taking AlphaMind from its current research prototype to a production-ready, responsibly operated research SaaS. Status is evidence-based: a capability is not complete merely because it appears in a design or SQL draft.

**Current release posture: NOT READY FOR PUBLIC OR PAID LAUNCH.** The app is research-only and has no broker execution. No production deployment is authorised by this roadmap.

## Current baseline (verified in repository)

| Capability | Status | Evidence / limitation |
|---|---|---|
| Flutter web/mobile client foundation | Partial | Flutter web and Android debug build are in CI; iOS signing/store release and end-to-end coverage remain open. |
| FastAPI backend and deterministic technical indicators | Implemented | SMA20, SMA50, RSI14 and momentum; alignment score is a heuristic, not a probability. |
| Twelve Data US OHLCV | Implemented, licensing gate open | Provider adapter and bounded in-process cache; validate plan entitlements, freshness and commercial display rights. |
| Twelve Data company statistics | Implemented, licensing gate open | Fundamentals adapter and UI panel; descriptive data only, not a valuation conclusion. |
| AI research coordinator/specialists | Partial | Optional lean/deep OpenAI interpretation; missing news/social/macro domains must abstain. |
| Accounts, watchlists and research history | Partial | PostgreSQL-backed email/password accounts, per-user watchlists and bounded history; email-verification token/API foundation is present (SHA-256 digest, expiry, single use, resend throttling and non-enumerating response). Password reset, security audit events, export/deletion, client verification UX and owner-configured SMTP validation remain open. |
| Historical simulation | Prototype | SMA20/SMA50 long/flat simulation; no point-in-time guarantees, corporate-action treatment, robust slippage, walk-forward or out-of-sample evidence. |
| CI | Partial | Main commit `2b8163887215466311850e26cc1779292592070d` passed all five jobs (run #51653927635: `backend`, `flutter`, `docker`, `security`, `flutter-security / osv-scan`; https://github.com/Kraken-Learns/Alphamind/actions/runs/51653927635). PR #26 exact head `e0ea913b62334e4c958b439c7367a544d54da62d` also passed all five jobs in run #51661767981 (https://github.com/Kraken-Learns/Alphamind/actions/runs/51661767981): backend tests, Flutter analysis/tests/web release build/Android debug build, Docker API+web builds and smoke tests, Python dependency audit/Gitleaks, and OSV scan. Its artifacts are OSV SARIF (expires 2026-12-29) and Docker build records (expire 2027-03-24); neither run provides a retained, signed, independently reproducible release-binary set. Flutter lockfile enforcement and OSV scanning are in CI. The rulesets API returned an empty list, and the live `main` branch record explicitly reports `protected: false` with required-status-check enforcement off; classic branch-protection read returned 403 to this integration. Branch protection is therefore absent, not merely unverified. |
| Production persistence | Partial | Railway Postgres with persistent volume is documented; versioned migrations and restore drills absent. |
| Subscription SaaS | Not implemented | No server-side entitlements, billing lifecycle or webhook verification. |
| Portfolio analytics/risk | Partial | Stateless API calculates user-supplied position weights and position/sector/currency/asset concentration; no persistence, FX conversion, sourced pricing, volatility, liquidity or drawdown yet. |
| Operations/security/compliance | Not ready | No full observability/SLO, incident process, security review or public-launch approval. |

## Product scope and market coverage

AlphaMind is a US and UK equities research and portfolio intelligence product, not a crypto product. The current backend and Twelve Data adapter support US equities only; UK exchange coverage, exchange-aware symbol identity, currency handling (GBP/USD), and UK-specific data validation remain explicit product-critical work. Do not represent UK coverage as available until the data source, symbol mapping, entitlements and tests are verified.

## Ordered delivery tracks

### P0 — Establish release gates and CI evidence
- [x] Backend test suite exists and runs in GitHub Actions.
- [x] Flutter analysis, widget tests, web release build and Android debug build are configured in CI.
- [x] Verify the latest `main` CI run is complete and green; commit `28f32bc` (run https://github.com/Kraken-Learns/Alphamind/actions/runs/51580509893).
- [x] Add Docker build validation for API and web images (PR #3; CI run https://github.com/Kraken-Learns/Alphamind/actions/runs/51554352282).
- [x] Add a minimal API container `/health` smoke test after the API image build in CI (PR #9; exact-head CI run https://github.com/Kraken-Learns/Alphamind/actions/runs/51579805579).
- [x] Add Python dependency vulnerability scanning (`pip-audit`) and repository secret scanning (Gitleaks); exact-head PR #10 CI run passed (https://github.com/Kraken-Learns/Alphamind/actions/runs/51580873633). Initial scan found vulnerable pytest 8.4.2 (PYSEC-2026-1845); pytest is now dev-only with patched minimum 9.0.3.
- [x] Add a web-container homepage and web-to-API proxy smoke test; exact-head PR #10 CI run passed (https://github.com/Kraken-Learns/Alphamind/actions/runs/51580873633).
- [x] Commit the Flutter dependency lockfile, enforce it in CI and scan the resolved lockfile with OSV; exact-head PR #11 CI run #156 passed (https://github.com/Kraken-Learns/Alphamind/actions/runs/51586040870); merged as `1f19091`.
- [x] Verify post-merge `main` CI after guarded engineering-loop workflow addition; commit `cd23c23` (run #173, https://github.com/Kraken-Learns/Alphamind/actions/runs/51591390693), all five jobs passed.
- [ ] Define required checks and branch protection; rulesets API returned `[]`; the live `main` branch API record reports `protected: false` and required-status-check enforcement `off` (classic branch-protection endpoint returned 403 to the connected integration). Owner must configure `main` protection in GitHub Settings → Branches (or a repository ruleset): require a pull request before merging; require at least one independent approval; dismiss stale approvals after new commits; require conversation resolution; require branches to be up to date; require the exact status contexts `backend`, `flutter`, `docker`, `security` and `flutter-security / osv-scan`; block force-pushes and branch deletion. Verify the saved settings in GitHub UI with an admin account. Do not grant bypass to automation. These settings are instructions, not evidence that protection is active.

Acceptance: every required CI job passes on the exact release commit; reproducible build artifacts and scan results are retained.

### P1 — Account security and abuse controls\n\nEmail verification configuration: AUTH_REQUIRE_VERIFIED_EMAIL (default false during rollout), SMTP_HOST, SMTP_PORT, optional SMTP_USERNAME/SMTP_PASSWORD, SMTP_FROM_EMAIL, and EMAIL_VERIFICATION_TOKEN_EXPIRE_MINUTES. Enable enforcement only after SMTP delivery and the client verification flow are validated in staging.
- [~] Backend email verification foundation: expiring single-use tokens are stored as SHA-256 digests, SMTP delivery is configurable, resend responses do not disclose account existence, and optional enforcement gates login and authenticated API access. Flutter verification UX, production SMTP credentials, enforcement rollout and migration adoption remain open.
- [ ] Password reset with single-use, short-lived tokens; never disclose whether an email is registered.
- [~] Login attempts are atomically rate-limited per normalized account identifier in shared PostgreSQL/SQLite persistence. Registration uses a shared fixed-window limit; forwarded client-IP attribution is enabled only when the immediate ASGI peer matches an explicitly configured `TRUSTED_PROXY_CIDRS` network. Tests cover untrusted peers, trusted proxy chains, malformed headers and invalid configuration. Deployment owners must configure the actual proxy CIDRs; an empty setting preserves peer-only attribution.
- [~] Access JWTs now require explicit type, issuer, audience, issued-at, expiry and session ID claims; persistent server-side sessions support immediate logout/revocation. PR #12 adds authenticated session listing/revocation API endpoints with account isolation tests; refresh-token rotation and client session-management UI remain open.
- [ ] Security audit events for authentication, account changes and sensitive data access; redact credentials and tokens.
- [ ] Account export/deletion and retention policy, including research history.

Acceptance: automated tests cover token expiry/replay, verification/reset lifecycle, brute-force throttling, account isolation, deletion and audit redaction. No public signup before this gate is signed off.

### P2 — Shared quotas, rate limits and usage metering
- [ ] Replace process-local AI request counter with durable, atomic shared quotas.
- [ ] Add per-account and per-IP request limits with endpoint-specific budgets and safe 429 responses.
- [ ] Record provider/LLM usage, model, token/call counts, user, timestamp and estimated cost; do not treat a call-count ceiling as a currency budget.
- [ ] Enforce free/premium quotas server-side and add provider-side spend alerts.
- [ ] Add concurrency, reset-boundary and multi-instance tests.

Acceptance: quota enforcement remains correct across concurrent requests, restarts and multiple API replicas; cost/usage reports reconcile with provider data.

### P3 — Database lifecycle and recovery
- [x] Add Alembic tooling and SQLAlchemy metadata integration (PR #19); initial baseline revision and production adoption remain blocked on schema inspection/reconciliation and an owner-approved recovery plan.
- [ ] Reconcile the existing ORM account schema with the future SQL schema; do not run the draft SQL blindly against production.
- [ ] Add automated encrypted backups, retention and access controls.
- [ ] Document and rehearse point-in-time restore into an isolated environment.
- [ ] Add migration rollback/forward-repair procedures and schema compatibility checks.

Acceptance: clean database upgrades from empty and current supported versions; a restore drill is timed, verified and documented before launch.

### P4 — Durable evidence and signal provenance
- [ ] Implement versioned migrations for assets, providers, source documents, evidence, signals, evaluations and model versions only after schema design review.
- [ ] Persist source/provider, publisher, canonical URL, publication time, retrieval time, content hash, licence reference, data version and expiry.
- [ ] Persist research run input hashes, model/prompt versions, agent outputs, evidence references and abstention reasons.
- [ ] Implement freshness/expiry policies, idempotent ingestion, deduplication and deletion/retention controls.
- [ ] Ensure API/UI visibly distinguish live, delayed, cached, stale, demo and unavailable data.

Acceptance: every displayed research claim can be traced to permitted source evidence and its as-of time; stale/missing evidence causes abstention or explicit degraded status.

### P5 — Quantitative validation and research integrity
- [ ] Define point-in-time datasets and prevent look-ahead, survivorship and corporate-action leakage.
- [ ] Add benchmark-aware return calculations and realistic commissions, spread, slippage, liquidity constraints and turnover.
- [ ] Add walk-forward, out-of-sample and regime-sliced evaluation with reproducible dataset/model/config hashes.
- [ ] Measure calibration, hit rate, precision/recall where applicable, drawdown, volatility, Sharpe/Sortino with caveats, turnover and confidence intervals.
- [ ] Compare against simple baselines and retain negative/failed experiment results.
- [ ] Keep heuristic alignment scores explicitly labelled as heuristics until calibrated and independently validated.

Acceptance: published performance claims have reproducible methodology, leakage tests, out-of-sample results, uncertainty and baseline comparisons. Backtests are never described as proof of future returns.

### P6 — Licensed intelligence integrations
- [ ] Create provider interfaces for filings, news and macro data without enabling feeds before contracts and entitlements are verified.
- [ ] Add provenance, licence metadata, rate limits, retry/backoff, cache TTL, provider health and data-quality checks.
- [ ] Integrate filings/news/macro only after legal/commercial approval and secure credentials are supplied.
- [ ] Integrate social sentiment only where platform terms permit collection, storage and redistribution; add manipulation/representativeness controls.
- [ ] Add tests proving unsupported or unavailable evidence domains abstain rather than hallucinate.

Acceptance: each feed has documented contractual permission, entitlement checks, source attribution, retention policy and freshness tests. No unlicensed ingestion or redistribution.

### P7 — Portfolio analytics and deterministic risk
- [~] Add stateless user-supplied holdings risk snapshot API (`POST /api/v1/portfolio/risk-snapshot`); no broker connection or persistence. Flutter portfolio UX and account-bound saved holdings remain open.
- [~] Calculate deterministic position weights, HHI/effective position count, top-five weight, and sector/currency/asset concentration from supplied values. FX conversion, sourced pricing, volatility, drawdown, liquidity and correlated exposure remain open.
- [ ] Add deterministic risk gates and explainable warnings; AI may explain but cannot override them.
- [ ] Clearly label delayed/missing prices and avoid personal investment recommendations.

Acceptance: risk calculations are deterministic, unit-tested, explainable and fail safely on incomplete data. No order routing or broker execution.

### P8 — Subscription and paid SaaS controls
- [ ] Define free/premium entitlements and feature/usage matrix.
- [ ] Enforce entitlements on every protected backend endpoint; UI visibility is not security.
- [ ] Integrate a payment provider only after account ownership, legal entity, tax and contract prerequisites are met.
- [ ] Verify webhook signatures, idempotency, replay protection, lifecycle transitions, refunds and cancellation.
- [ ] Add billing reconciliation, customer support/admin workflows and audit trails.

Acceptance: entitlement tests cover every tier and lifecycle state; no paid launch until payment/legal/tax setup and webhook security are reviewed.

### P9 — Observability and operational resilience
- [ ] Add structured logs, request IDs, redaction, metrics and distributed tracing where justified.
- [ ] Define availability/latency/error/provider-freshness SLOs and actionable alerts.
- [ ] Add provider timeout/retry/circuit-breaker policy and graceful degradation.
- [ ] Add incident response, escalation, security incident and provider outage runbooks.
- [ ] Add dependency health, backup age, quota exhaustion and cost anomaly monitoring.

Acceptance: staging drills demonstrate detection, diagnosis and recovery for API failure, provider outage, quota exhaustion and database restore.

### P10 — Product quality and release readiness
- [ ] Complete accessible responsive web/mobile flows for onboarding, authentication, scanner, fundamentals, research history and watchlists.
- [ ] Add integration and end-to-end tests against a deterministic staging environment.
- [ ] Add iOS release build/signing, Android signing, store metadata/privacy disclosures and staged rollout/rollback checklists.
- [ ] Verify data freshness and disclaimers across all surfaces; remove misleading placeholder/demo affordances from live paths.
- [ ] Complete privacy, security, licensing, consumer-protection and app-store policy review with qualified human reviewers.

Acceptance: release candidate passes accessibility, E2E, device, security and operational checklists; all external approvals are recorded.

## External prerequisites (cannot be fabricated by engineering)
- Twelve Data commercial/redistribution entitlement and any additional data-provider contracts.
- Production secrets and owner-controlled payment/provider accounts.
- Legal, privacy, tax, regulatory and app-store review.
- Human approval of production deployment and release.

## Five-minute engineering automation (enabled; first scheduled heartbeat verified)

- `.github/workflows/engineering-loop.yml` defines a GitHub Actions cron trigger (`*/5 * * * *`) using the official OpenAI Codex GitHub Action, plus a credential-free schedule-heartbeat job.
- The workflow is enabled on `main` (workflow state `active`). The repository-wide Actions query `event=schedule` now returns one genuine scheduled run: #51664384181, event `schedule`, head `main` SHA `2b8163887215466311850e26cc1779292592070d`, created 2026-12-24 20:47:37 UTC; https://github.com/Kraken-Learns/Alphamind/actions/runs/51664384181. Its `schedule-heartbeat` job and `Record scheduled trigger delivery` step completed successfully at 20:47:47 UTC. The `agent` job completed successfully but skipped the bounded-work steps because PR #26 was open; `propose-pull-request` was consequently skipped. This proves at least one real cron delivery and heartbeat, not sustained cadence or successful autonomous code delivery. Manual dispatch run #51598383902 remains separate and is not scheduler proof. A concurrency group prevents overlapping loops; runs coalesce when a prior run is still active. The model call is skipped while any PR is open, avoiding duplicate work and repeated API spend. Each active cycle selects at most one bounded task and opens a draft PR; it never merges or deploys.
- The model job has read-only GitHub permissions and a workspace-only Codex profile. A separate job applies the generated patch and creates the draft PR. CI can be dispatched against the exact automation branch after `workflow_dispatch` is enabled on the CI workflow.
- Activation requires the repository Actions secret `OPENAI_API_KEY` and the repository setting that permits GitHub Actions to create pull requests. The initial setup PR itself may require a manual CI run because `GITHUB_TOKEN` does not trigger other workflows on PR creation; subsequent automation PRs request CI with `workflow_dispatch`.
- GitHub scheduled workflows are best-effort and may be delayed; five minutes is the requested trigger interval, not a guaranteed completion interval. The heartbeat provides observable proof of scheduler delivery, but cannot force GitHub to dispatch a disabled or delayed schedule.

## Execution rules
1. Work one bounded milestone at a time on an isolated branch.
2. Write acceptance criteria and tests before calling a milestone complete.
3. Keep the roadmap status and evidence links current in every PR.
4. Merge only after all required CI checks are green and the diff is reviewed; never self-approve or bypass branch protections.
5. Do not deploy, alter production infrastructure/secrets/billing, run destructive migrations, add unlicensed feeds or enable broker execution without separate explicit approval.
6. If a milestone depends on a contract, credential, account, legal decision or owner-only action, implement only the safe interface and mark the dependency blocked.
7. **Do not label AlphaMind launch-ready until all applicable P0–P10 acceptance gates are evidenced and the owner has approved the release.**


### P0 evidence refresh — 2026-12-24 22:42 UTC

- PR #26 updated head `2adb4051daab6ac322f17607f6c940b0d95259e2` completed exact-head CI run #51672157464 successfully. All five jobs passed: `backend`, `flutter`, `docker`, `security`, and `flutter-security / osv-scan`. The Flutter job completed analysis, tests, web release build and Android debug APK build; Docker built and smoke-tested API and web images; security completed dependency audit and secret scan.
- Run artifacts: OSV SARIF artifact #17803206795 expires 2026-12-29 21:43 UTC; Docker build records #17802742672 and #17803610803 expire 2027-03-24 21:43 UTC. These are CI evidence/build records, not a signed, reproducible release artifact set.
- Repository-wide Actions query `event=schedule` currently returns exactly one run: #51664384181, completed successfully on main SHA `2b8163887215466311850e26cc1779292592070d` at 2026-12-24 20:47 UTC. This confirms one real cron delivery only; the heartbeat job succeeded while agent/proposal work skipped because PR #26 was open. Sustained cadence is not yet evidenced.
- Engineering-loop workflow remains active. Main remains `2b8163887215466311850e26cc1779292592070d`; live branch API still reports `protected: false`, required checks off, and rulesets remain empty. Owner-deferred branch protection remains an explicit P0 release blocker.
- PR #26 remains open and mergeable. Its only review is the existing owner-authored `COMMENTED` review; no independent approval or review threads exist. No open issues were returned by issue search (repository metadata reports one open issue count, requiring reconciliation on the next inspection).
- Remaining P0: independent review; owner configuration and verification of required branch protection; sustained scheduled heartbeat evidence; reproducible signed release artifacts and retained scan evidence. Do not merge or mark P0 complete on CI success alone.

### P0 evidence refresh — 2026-12-25 10:26 UTC

- Current PR #26 head `0a53c98a2ccf2649fd27984691f312ae8c753a89` completed exact-head CI run #51680334789 successfully. All five jobs passed: `backend`, `flutter`, `docker`, `security`, and `flutter-security / osv-scan`. Flutter analysis, tests, web release build and Android debug build passed; Docker API/web image builds and smoke tests passed.
- Exact-head artifacts: OSV SARIF #17806945643 (SHA-256 `a9d94031d1c11bca9b81020ba2e10dbd21150b4046bb33bce09b56e6c0572e9b`, expires 2026-12-29 22:43:35 UTC); Docker build records #17806643510 and #17805704446 (expire 2027-03-24 22:42:52 UTC). These are CI artifacts/build records, not signed, reproducible release binaries.
- Repository-wide Actions query `event=schedule` returns three completed successful scheduled runs on main SHA `2b8163887215466311850e26cc1779292592070d`: #51664384181 (2026-12-24 20:47:37 UTC), #51697212180 (2026-12-25 00:52:19 UTC), and #51744734143 (2026-12-25 07:07:09 UTC). Each run's `schedule-heartbeat` job and delivery-recording step succeeded. In all three, the agent's bounded-work steps skipped because PR #26 was open and proposal creation was skipped. This establishes repeated scheduler delivery, not autonomous engineering execution.
- Workflow `.github/workflows/engineering-loop.yml` remains `active`. Main remains `2b8163887215466311850e26cc1779292592070d`; live branch state is `protected: false`, required-status enforcement off, and repository rulesets are empty. Owner-deferred branch protection remains an explicit P0 blocker.
- PR #26 remains open and mergeable, with one owner-authored `COMMENTED` review (not an approval), no independent approval, no requested reviewers and no inline review threads. Open-issue search returns zero issues; repository summary's open count of one corresponds to the single open PR.
- Remaining P0: independent review/approval; owner configuration and verification of required branch protection; a signed, reproducible release artifact set with appropriately retained scan evidence; and evidence that the scheduled engineering loop can execute a bounded increment after the PR gate clears. Do not merge or mark P0 complete on CI and heartbeat evidence alone.


### Guarded PR auto-merge — 2026-12-25

- Added `.github/workflows/guarded-auto-merge.yml` on the existing PR #26 branch. This is a guarded workflow merge, not GitHub's native auto-merge feature: native auto-merge requires repository merge-protection rules, and `main` is currently unprotected because the owner deferred that configuration.
- The workflow evaluates PRs after the `CI` workflow completes, on PR/review events, and on a ten-minute scheduled fallback. It merges only same-repository, non-draft PRs targeting current `main`, with a clean merge state and all five required checks successful on the exact current head: `backend`, `flutter`, `docker`, `security`, and `flutter-security / osv-scan`.
- It additionally requires at least one independent approval attached to the exact current head, no outstanding `CHANGES_REQUESTED` review, all review threads resolved (and fully paginated), and no `manual-merge` label. It refuses owner-sensitive auth, billing, payments, migration, deployment, infrastructure, credential, Codex-governance and core CI workflow changes. The final GitHub merge request includes the evaluated head SHA, preventing a stale-head merge. The workflow token has no branch-protection bypass; GitHub protections, if later configured, remain enforced.
- PR #26 itself is not eligible: its only reviews are owner-authored `COMMENTED` reviews, so there is no independent approval. This bootstrap PR must receive independent review before it can be merged; the new workflow only becomes active from the default branch after that merge.
- Latest exact-head CI before this workflow addition: PR #26 head `7dff13505a4dff8ee5cdf51622257770d7c149a1`, run #51770560022; all five jobs passed. Artifacts: OSV SARIF #17842801125 (expires 2026-12-30 10:28:51 UTC) and Docker build records #17843170292 and #17842439355 (expire 2027-03-25 10:28:29 UTC). These are CI artifacts, not signed reproducible release binaries. A new exact-head CI run is required after the auto-merge workflow and this roadmap update.
- Repository-wide `event=schedule` history remains three successful deliveries (#51664384181, #51697212180, #51744734143); the workflow is active, but all three engineering-agent steps skipped because PR #26 was open. Main remains `2b8163887215466311850e26cc1779292592070d`, unprotected, with no rulesets. No open issues were returned; PR #26 is the sole open PR.
- Remaining P0 is unchanged: independent review/approval, owner-controlled branch protection, signed reproducible release artifacts with retained scan evidence, and evidence of a scheduled engineering cycle completing a bounded task. Do not treat the auto-merge workflow or green CI as satisfying those gates.


### Guarded auto-merge implementation — 2026-12-25 10:37 UTC

- Added `.github/workflows/guarded-auto-merge.yml` to the existing PR #26 branch. It evaluates only the live PR head, requires all five named CI checks to succeed on that exact SHA, an independent approval tied to that SHA, no outstanding changes-requested review, all review threads resolved, current-main/clean merge state, and no manual-merge label. It skips owner-sensitive file paths and submits the final merge request with the evaluated head SHA to prevent stale-head merges.
- Hardened the workflow after review: it requires the owner-managed repository Actions variable `ALPHAMIND_AUTOMERGE_PROTECTION_ACK=true` before enabling GitHub native auto-merge. Set this variable only after configuring and verifying strict `main` branch protection with all five CI contexts, at least one approval, and stale-approval dismissal. The workflow itself and other owner-sensitive paths are excluded from automatic merging and require manual review. It uses `gh pr merge --auto --squash`, not the direct merge API, and has no bypass permission.
- This is a bootstrap change: it is not active from the default branch until PR #26 is independently reviewed and merged. PR #26 cannot auto-merge itself; it requires independent human approval and manual merge. The current review history remains two owner-authored `COMMENTED` reviews, no independent approval, and zero review threads.
- Current repository evidence: main `2b8163887215466311850e26cc1779292592070d`; `main` is still `protected: false`, required status checks are off, and rulesets are empty. Therefore the new workflow will deliberately skip every candidate until the owner enables branch protection and all five strict required checks. This respects the owner's deferral and avoids silently treating a custom script as a substitute for repository policy.
- The exact-head CI run for PR #26 head `d5796f0f9b9e187e99f1dedd080bd40df4db2ba1` is run #51771580637, queued at 2026-12-25 10:36:42 UTC; it is not yet evidence of passing checks and has no artifacts yet. Earlier runs were cancelled as new commits superseded their heads. The separate guarded-auto-merge workflow's PR-event evaluation succeeded but correctly skipped merging because the branch-protection gate is absent.
- Repository-wide schedule history currently contains three successful genuine `event=schedule` runs (#51664384181, #51697212180, #51744734143); all ran on main SHA `2b8163887215466311850e26cc1779292592070d`. This proves three deliveries, not a bounded engineering increment: agent/proposal work was skipped while PR #26 remained open.
- Remaining P0 blockers: independent review and manual bootstrap merge of PR #26; owner-configured strict branch protection with the five required checks; exact-head CI completion; signed reproducible release artifacts with retained scan evidence; and a scheduled cycle that completes one bounded increment. No P1+ work is started while P0 remains blocked.


- Owner action before automatic merging can operate: configure `main` protection with strict up-to-date required checks (`backend`, `flutter`, `docker`, `security`, `flutter-security / osv-scan`), at least one required independent approval, dismiss stale approvals, require conversation resolution, and block force-push/deletion. Then set repository Actions variable `ALPHAMIND_AUTOMERGE_PROTECTION_ACK=true`. The workflow deliberately skips all PRs while this acknowledgement is absent; no branch protection or variable was changed by this run.
- The workflow job permissions are limited to contents/pull-requests write and checks read. It does not request repository administration permissions, does not call the direct merge API, and never self-approves.


### P0 evidence refresh — 2026-12-25 11:39 UTC

- Live default branch remains `main` at `2b8163887215466311850e26cc1779292592070d`. Its branch API record reports `protected: false`, required-status enforcement `off`, and no required contexts. Repository rulesets remain empty; the classic protection endpoint remains inaccessible to this integration (403). Branch protection is confirmed absent. Owner must configure and verify it in GitHub Settings; automation has not changed settings or variables.
- PR #26 remains the only open PR and is mergeable, targeting current main. Its live head is `a4ad80c9f836ad8b34be01cc756633bbc326c3a0`. Exact-head CI run #51771973116 completed successfully with all five required jobs: `backend`, `flutter`, `docker`, `security`, and `flutter-security / osv-scan`. The separate guarded-auto-merge evaluation run #51771972848 also completed successfully; it is not a merge and cannot activate the workflow while owner branch protection/acknowledgement is absent. Exact-head CI artifacts are OSV SARIF (expires 2026-12-30 10:40:33 UTC) and two Docker build records (expire 2027-03-25 10:40:01 UTC). They are not a signed, independently reproducible release artifact set.
- Review state was rechecked: two reviews, both owner-authored `COMMENTED` reviews (neither approval); no independent approval, no requested reviewers, and zero inline review threads. Do not self-approve or merge. The PR adds a guarded auto-merge workflow but itself remains a bootstrap/manual-review change.
- Repository-wide `event=schedule` history was queried again and returns three genuine scheduled deliveries: #51664384181 (2026-12-24 20:47:37 UTC), #51697212180 (2026-12-25 00:52:19 UTC), and #51744734143 (2026-12-25 07:07:09 UTC), all completed successfully on main SHA `2b8163887215466311850e26cc1779292592070d`. The latest inspected scheduled run's heartbeat job succeeded; agent work remained gated because PR #26 was open. The engineering-loop workflow remains `active`. This proves repeated scheduler delivery, not a bounded engineering increment or sustained five-minute cadence.
- Open-issue search returned zero issues; PR #26 is the sole open pull request. Closed PR history confirms earlier P1 foundations (email verification, trusted-proxy attribution and Alembic tooling) and P7 concentration snapshot were merged, but their documented external and validation gates remain.
- P0 remains blocked by owner-configured strict branch protection, independent human approval and bootstrap merge of PR #26, signed reproducible release artifacts with retained scan evidence, and evidence of a scheduled bounded engineering increment after the open-PR gate clears. Do not begin P1 until P0 is accepted; no P1+ work was started in this run.


### P0 evidence refresh — 2026-12-25 12:38 UTC

- Live `main` remains `2b8163887215466311850e26cc1779292592070d` (verified signed commit). PR #26 is the sole open PR, targets current main, and is mergeable; its current head is `6c191cd3b0e68b50614944f06f9113becf575a64`. Closed PR history was inspected; open-issue search returns zero issues.
- Exact-current-head CI run #51779365674 completed successfully on `6c191cd3`: `backend`, `flutter`, `docker`, `security`, and `flutter-security / osv-scan` all succeeded. Its two Docker build records expire 2027-03-25 11:40:38 UTC; OSV SARIF expires 2026-12-30 11:41:10 UTC. These are temporary workflow artifacts with digests, not a signed reproducible release artifact set. The main push CI run #51653927635 also has all five jobs successful; its SARIF expires 2026-12-29 19:35:25 UTC and Docker build records expire 2027-03-24 19:35:05 UTC.
- Guarded-auto-merge evaluation run #51779365391 completed successfully, but that is only the workflow evaluation. PR #26 has two owner-authored `COMMENTED` reviews, zero approvals, zero independent reviews, and zero review threads. It remains a bootstrap/manual-review PR. Do not merge or self-approve.
- The engineering-loop workflow `.github/workflows/engineering-loop.yml` is `active`. Repository-wide `event=schedule` history still returns exactly three successful deliveries: #51664384181 (2026-12-24 20:47:37 UTC), #51697212180 (2026-12-25 00:52:19 UTC), and #51744734143 (2026-12-25 07:07:09 UTC), each on main SHA `2b816388`. The latest delivery remains the latest observed scheduled run; no newer schedule event appeared by this inspection. These establish scheduler delivery, not an autonomous bounded engineering increment or a guaranteed five-minute cadence.
- Rulesets remain empty. The branch-protection read endpoint still returns 403 to this integration; prior live branch metadata reported `protected: false` and required status checks off. Owner must configure and verify strict protection in GitHub UI; no settings or acknowledgement variable were changed.
- P0 remains blocked by owner-configured strict branch protection, independent human approval and bootstrap merge of PR #26, a signed reproducible release artifact set with retained scan evidence, and proof that a scheduled cycle completes one bounded increment after the open-PR gate clears. P1 and later tracks remain blocked in dependency order. No P1+ implementation was started.


### P0 evidence refresh — 2026-12-25 13:36 UTC

- Live default branch remains `main` at signed commit `2b8163887215466311850e26cc1779292592070d`. The live branch API reports `protected: false`, required-status enforcement `off`, and no required contexts; repository rulesets endpoint returns an empty array. The classic protection endpoint returns 403 to this integration. Branch protection is therefore confirmed absent by branch metadata; owner configuration and verification in GitHub Settings are required. No settings or acknowledgement variables were changed.
- PR #26 remains the only open PR (closed history #1–#25 inspected); it targets current main, is open and mergeable, and its current head is `a608334a84273548a64bfde64de6c3d07a429d43`. Open-issue search returns zero issues. PR #26 has two owner-authored `COMMENTED` reviews, zero approvals, zero independent reviews, and zero inline review threads. It remains a bootstrap/manual-review PR; do not self-approve or merge.
- Exact-current-head CI run #51786458316 completed successfully on `a608334a`: `backend`, `flutter`, `docker`, `security`, and `flutter-security / osv-scan` all succeeded. Artifacts: two Docker build records (SHA-256 `541b51d294140779e189422b9527ed2f0002c734a893d58875b02c00a3d8b126` and `24c0d3403de7b825a7128284aebb9f8d3be8b56eb5fa9349ab87b4b6a75a5b0f`, expire 2027-03-25 12:39:29 UTC) and OSV SARIF (SHA-256 `e4a531f9f7eb09412fd1001af5060b9bb0ab27b690d4c306737d8521cbfa5f41`, expires 2026-12-30 12:39:50 UTC). These are temporary workflow artifacts, not a signed reproducible release artifact set. Guarded-auto-merge evaluation #51786458124 completed successfully but did not constitute approval or merge.
- Repository-wide `event=schedule` history was queried again and still returns exactly three deliveries: #51664384181 (2026-12-24 20:47:37 UTC), #51697212180 (2026-12-25 00:52:19 UTC), and #51744734143 (2026-12-25 07:07:09 UTC), all successful on main SHA `2b816388`. Workflow `.github/workflows/engineering-loop.yml` is active and declares cron `*/5 * * * *`. In latest scheduled run #51744734143, the heartbeat succeeded, the agent job completed, and PR-proposal job was skipped because an open PR existed. This proves scheduler delivery and gate operation, not a completed bounded engineering increment or reliable five-minute cadence.
- The main-branch roadmap was also read directly and is stale: its CI baseline still cites commit `46489e270293a320e14e0d4cc2209048edd337c4` / run #51644133366 and its scheduler paragraph still describes schedule delivery as unverified. This PR-branch refresh records the newer verified evidence; after PR #26 is reviewed and merged, ensure the resulting main roadmap reflects this evidence rather than leaving the stale baseline.
- P0 remains blocked by owner-configured strict branch protection, independent human approval and bootstrap merge of PR #26, a signed reproducible release artifact set with retained scan evidence, and proof of a scheduled bounded engineering increment after the open-PR gate clears. P1 and later tracks remain blocked in dependency order. No P1+ implementation was started.
