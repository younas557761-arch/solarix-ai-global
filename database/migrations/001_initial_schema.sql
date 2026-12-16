-- SOLARIX AI initial PostgreSQL schema
-- Portable PostgreSQL; no Supabase-specific functions or auth dependency.
-- Apply to a new database. Keep secrets out of this migration.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TABLE public.users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email text NOT NULL UNIQUE,
  password_hash text NOT NULL,
  full_name text NOT NULL,
  email_verified_at timestamptz,
  account_status text NOT NULL DEFAULT 'pending_verification'
    CHECK (account_status IN ('pending_verification','active','suspended','closed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.organisations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  legal_name text,
  country_code char(2),
  billing_email text,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','suspended','closed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.organisation_memberships (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid NOT NULL REFERENCES public.organisations(id) ON DELETE RESTRICT,
  user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
  role text NOT NULL CHECK (role IN ('owner','client_admin','client_member','platform_admin','platform_operator')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (organisation_id, user_id)
);

CREATE TABLE public.projects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid NOT NULL REFERENCES public.organisations(id) ON DELETE RESTRICT,
  created_by uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
  project_code text NOT NULL UNIQUE,
  title text NOT NULL,
  service_type text NOT NULL CHECK (service_type IN ('image_annotation','video_annotation','text_labeling','audio_transcription','model_evaluation','custom')),
  instructions text NOT NULL,
  acceptance_criteria jsonb NOT NULL DEFAULT '{}'::jsonb,
  output_format text,
  budget_amount numeric(14,2) CHECK (budget_amount IS NULL OR budget_amount >= 0),
  budget_currency char(3),
  deadline_at timestamptz,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','submitted','queued','processing','quality_check','correction_requested','quality_passed','packaging','delivered','client_reviewed','closed','needs_client_clarification','failed','cancelled','expired')),
  retry_limit integer NOT NULL DEFAULT 3 CHECK (retry_limit BETWEEN 0 AND 10),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.project_files (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid NOT NULL REFERENCES public.organisations(id) ON DELETE RESTRICT,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE RESTRICT,
  uploaded_by uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
  storage_key text NOT NULL UNIQUE,
  original_filename text NOT NULL,
  mime_type text NOT NULL,
  size_bytes bigint NOT NULL CHECK (size_bytes >= 0),
  sha256 text,
  scan_status text NOT NULL DEFAULT 'pending' CHECK (scan_status IN ('pending','clean','quarantined','rejected')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (organisation_id, id)
);

CREATE TABLE public.engine_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid NOT NULL REFERENCES public.organisations(id) ON DELETE RESTRICT,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE RESTRICT,
  engine_name text NOT NULL CHECK (engine_name IN ('worker','quality','delivery')),
  run_number integer NOT NULL CHECK (run_number > 0),
  status text NOT NULL CHECK (status IN ('queued','running','succeeded','failed','cancelled','timed_out')),
  provider_key text,
  model_key text,
  input_manifest jsonb NOT NULL DEFAULT '{}'::jsonb,
  output_manifest jsonb NOT NULL DEFAULT '{}'::jsonb,
  error_code text,
  error_message text,
  started_at timestamptz,
  finished_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (project_id, engine_name, run_number)
);

CREATE TABLE public.quality_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid NOT NULL REFERENCES public.organisations(id) ON DELETE RESTRICT,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE RESTRICT,
  worker_run_id uuid NOT NULL REFERENCES public.engine_runs(id) ON DELETE RESTRICT,
  quality_run_id uuid NOT NULL REFERENCES public.engine_runs(id) ON DELETE RESTRICT,
  rubric_version text NOT NULL,
  passed boolean NOT NULL,
  score numeric(6,3) CHECK (score IS NULL OR score BETWEEN 0 AND 100),
  issues jsonb NOT NULL DEFAULT '[]'::jsonb,
  correction_instructions jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (quality_run_id)
);

CREATE TABLE public.deliveries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid NOT NULL REFERENCES public.organisations(id) ON DELETE RESTRICT,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE RESTRICT,
  delivery_run_id uuid NOT NULL UNIQUE REFERENCES public.engine_runs(id) ON DELETE RESTRICT,
  quality_report_id uuid NOT NULL REFERENCES public.quality_reports(id) ON DELETE RESTRICT,
  manifest jsonb NOT NULL,
  checksum_sha256 text,
  delivered_at timestamptz NOT NULL DEFAULT now(),
  client_review_status text NOT NULL DEFAULT 'awaiting_review'
    CHECK (client_review_status IN ('awaiting_review','accepted','change_requested','disputed'))
);

CREATE TABLE public.client_feedback (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid NOT NULL REFERENCES public.organisations(id) ON DELETE RESTRICT,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE RESTRICT,
  delivery_id uuid NOT NULL REFERENCES public.deliveries(id) ON DELETE RESTRICT,
  submitted_by uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
  rating smallint CHECK (rating BETWEEN 1 AND 5),
  feedback_text text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.audit_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid REFERENCES public.organisations(id) ON DELETE RESTRICT,
  actor_user_id uuid REFERENCES public.users(id) ON DELETE SET NULL,
  actor_type text NOT NULL CHECK (actor_type IN ('user','system','worker_engine','quality_engine','delivery_engine')),
  event_type text NOT NULL,
  resource_type text NOT NULL,
  resource_id uuid,
  event_data jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id uuid NOT NULL REFERENCES public.organisations(id) ON DELETE RESTRICT,
  project_id uuid REFERENCES public.projects(id) ON DELETE RESTRICT,
  invoice_number text NOT NULL UNIQUE,
  amount numeric(14,2) NOT NULL CHECK (amount >= 0),
  currency char(3) NOT NULL,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','issued','paid','overdue','void','refunded')),
  issued_at timestamptz,
  due_at timestamptz,
  paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX projects_org_status_created_idx ON public.projects (organisation_id, status, created_at DESC);
CREATE INDEX projects_deadline_idx ON public.projects (deadline_at) WHERE deadline_at IS NOT NULL;
CREATE INDEX project_files_project_idx ON public.project_files (organisation_id, project_id, created_at);
CREATE INDEX engine_runs_project_idx ON public.engine_runs (organisation_id, project_id, created_at);
CREATE INDEX quality_reports_project_idx ON public.quality_reports (organisation_id, project_id, created_at);
CREATE INDEX deliveries_org_project_idx ON public.deliveries (organisation_id, project_id, delivered_at DESC);
CREATE INDEX feedback_org_created_idx ON public.client_feedback (organisation_id, created_at DESC);
CREATE INDEX audit_org_created_idx ON public.audit_events (organisation_id, created_at DESC);
CREATE INDEX invoices_org_status_idx ON public.invoices (organisation_id, status, created_at DESC);

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['users','organisations','projects','invoices']
  LOOP
    EXECUTE format('CREATE TRIGGER %I_set_updated_at BEFORE UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.set_updated_at()', t, t);
  END LOOP;
END $$;

-- Security is enforced in the application API using authenticated memberships.
-- Do not expose this database directly to browsers. The API must scope every query
-- to the authenticated organisation and validate ownership on every file/project.
-- Before production, create a least-privilege DB role for the API and a separate
-- migration role. Add integration tests proving cross-organisation reads/writes fail.
