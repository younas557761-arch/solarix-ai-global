# SOLARIX AI Platform Architecture

Status: implementation blueprint; not a claim that the platform is live.

## Product model
SOLARIX AI is designed as a human-free, three-engine automated service platform:
1. Worker Engine: executes the client's task using task-specific processors/models.
2. Quality Engine: independently validates outputs against a versioned rubric, returns structured correction instructions, and requests another Worker run when needed.
3. Delivery Engine: packages only quality-approved outputs, publishes them to the client's project dashboard, sends notifications, and records client feedback.

No employee task-processing or manual QA queue is part of the intended workflow. The Admin Dashboard is for system oversight, configuration, operational metrics, exception visibility, billing records and audit trails. It does not imply a human must approve ordinary tasks.

## Processing lifecycle
draft -> submitted -> queued -> processing -> quality_check -> (correction_requested -> queued) repeated -> quality_passed -> packaging -> delivered -> client_reviewed / closed.

Terminal/exception states: failed, needs_client_clarification, cancelled, expired.
A bounded retry policy is mandatory. If the retry limit is reached, stop safely, preserve all attempts and reports, mark the task needs_client_clarification or failed, and explain why. Never silently deliver a failed or unverified result.

## Three engine contracts
- Worker input: project/task IDs, authorised file references, instructions, output schema, model/provider adapter and deadline.
- Worker output: versioned artifact references, structured metadata, execution metrics and warnings.
- Quality input: exact worker attempt and rubric version.
- Quality output: pass/fail, score, issue list, machine-readable correction instructions, rubric version and evidence references.
- Delivery input: only a passing attempt plus policy checks.
- Delivery output: immutable delivery manifest, client-visible files, timestamps, checksum and notification status.

Engines communicate through a durable task queue/event bus and idempotent job handlers. PostgreSQL is the source of truth. File bytes live in private object storage behind a replaceable storage adapter; never expose raw storage credentials or public unrestricted buckets.

## Required platform areas
- Public marketing site and service descriptions
- Client registration, login, organisation/workspace, roles, dashboard
- Project submission: service type, instructions, file upload, budget/currency, deadline, output format and acceptance criteria
- Project timeline, processing status, attempts, quality reports and delivery downloads
- Three independent engine services with replaceable model/provider adapters
- Admin dashboard: users, organisations, projects, queue health, engine status, quality trends, failures, retry counts, usage, invoices/payment records, audit log and configuration
- Client feedback/review and change-request workflow
- Notifications, email verification, password reset, terms, privacy, data retention and account deletion/export
- Security: tenant isolation, least privilege, signed upload/download URLs, malware scanning, file size/type limits, encryption in transit/at rest, rate limiting, audit logs, backups and abuse controls.

## Core design constraints
- Portable PostgreSQL; do not make Supabase a core dependency.
- Backend, authentication, queue, storage and AI providers must be replaceable adapters.
- Never put model/API secrets in browser code or Git.
- Do not claim full automation is infallible. Each task type needs measurable acceptance criteria, independent validation and bounded retries.
- AI inference and secure file processing at scale may require paid compute/storage. A free static website deployment does not provide a production AI processing backend.
- Build and test in stages. The current repository began as a static HTML/CSS/JS marketing site; this blueprint and schema are foundation work, not a completed production service.

## Suggested service boundaries
- web: public site, client portal, admin portal
- api: auth, tenant/project APIs, upload intents, status and delivery APIs
- orchestrator: durable state machine, queue dispatch, retry policy
- worker-engine: task-specific execution adapters
- quality-engine: independent validators and correction planner
- delivery-engine: package, checksum, publish and notify
- postgres: relational system of record
- object-storage: private files, accessed through signed URLs
- queue: durable jobs/events, replaceable provider

## Initial MVP sequence
1. Database schema and security model.
2. Backend authentication, organisations and tenant-scoped project APIs.
3. Private file upload/download and project submission.
4. Queue + orchestrator with a simulated worker/quality/delivery pipeline.
5. One real task type (image bounding-box annotation) end-to-end.
6. Admin observability, client feedback, notifications and billing records.
7. Add more task types only after measurable tests pass.

## Honest launch boundary
Until backend services, database, private storage, authentication and engine workers are deployed and tested, the live website remains informational. Do not invite clients to upload confidential data or promise automatic production delivery yet.
