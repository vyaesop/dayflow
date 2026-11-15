-- Row-level security: a database-level tenant backstop.
-- See docs/security/tenant-isolation.md. Policies read two transaction-local
-- settings the API sets on every query when DB_RLS=enforce:
--   app.account_id  the account whose rows are visible ('' = none)
--   app.rls_bypass  'on' inside withRlsBypass() (sign-in, job worker, ...)
-- The role running this migration (the table owner) gets an explicit
-- allow-all policy, so DB_RLS=off deployments connected as the owner keep
-- working; the app role used with DB_RLS=enforce must not own the tables.

CREATE OR REPLACE FUNCTION dayflow_rls_visible(acc uuid) RETURNS boolean
  LANGUAGE sql STABLE PARALLEL SAFE
  AS $$
    SELECT acc = nullif(current_setting('app.account_id', true), '')::uuid
        OR coalesce(current_setting('app.rls_bypass', true), '') = 'on'
  $$;
--> statement-breakpoint

-- 1. Denormalise account_id onto child tables (backfilled, NOT NULL, kept
--    correct by BEFORE INSERT/UPDATE triggers that copy it from the parent,
--    so no application insert has to supply it). Under RLS the parent lookup
--    is itself filtered: a child row can only be attached to a parent of the
--    caller's own account.
CREATE OR REPLACE FUNCTION dayflow_account_from_board() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.account_id := (SELECT b.account_id FROM boards b WHERE b.id = NEW.board_id);
  RETURN NEW;
END $$;
--> statement-breakpoint
CREATE OR REPLACE FUNCTION dayflow_account_from_item() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.account_id := (SELECT i.account_id FROM items i WHERE i.id = NEW.item_id);
  RETURN NEW;
END $$;
--> statement-breakpoint
CREATE OR REPLACE FUNCTION dayflow_account_from_workspace() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.account_id := (SELECT w.account_id FROM workspaces w WHERE w.id = NEW.workspace_id);
  RETURN NEW;
END $$;
--> statement-breakpoint
CREATE OR REPLACE FUNCTION dayflow_account_from_team() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.account_id := (SELECT t.account_id FROM teams t WHERE t.id = NEW.team_id);
  RETURN NEW;
END $$;
--> statement-breakpoint
CREATE OR REPLACE FUNCTION dayflow_account_from_update() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.account_id := (SELECT u.account_id FROM updates u WHERE u.id = NEW.update_id);
  RETURN NEW;
END $$;
--> statement-breakpoint
CREATE OR REPLACE FUNCTION dayflow_account_from_webhook() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.account_id := (SELECT w.account_id FROM webhooks w WHERE w.id = NEW.webhook_id);
  RETURN NEW;
END $$;
--> statement-breakpoint
CREATE OR REPLACE FUNCTION dayflow_account_from_file_parent() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.account_id := coalesce(
    (SELECT b.account_id FROM boards b WHERE b.id = NEW.board_id),
    (SELECT i.account_id FROM items i WHERE i.id = NEW.item_id),
    (SELECT u.account_id FROM updates u WHERE u.id = NEW.update_id));
  RETURN NEW;
END $$;
--> statement-breakpoint

DO $$
DECLARE
  -- child table, parent kind, parent key column(s) — parents before children.
  spec text[];
  specs text[][] := ARRAY[
    ARRAY['items', 'board', 'board_id'],
    ARRAY['groups', 'board', 'board_id'],
    ARRAY['columns', 'board', 'board_id'],
    ARRAY['board_views', 'board', 'board_id'],
    ARRAY['board_members', 'board', 'board_id'],
    ARRAY['board_team_members', 'board', 'board_id'],
    ARRAY['board_favorites', 'board', 'board_id'],
    ARRAY['recent_visits', 'board', 'board_id'],
    ARRAY['board_agile_settings', 'board', 'board_id'],
    ARRAY['status_workflows', 'board', 'board_id'],
    ARRAY['sprints', 'board', 'board_id'],
    ARRAY['item_ranks', 'board', 'board_id'],
    ARRAY['releases', 'board', 'board_id'],
    ARRAY['item_status_history', 'board', 'board_id'],
    ARRAY['automation_runs', 'board', 'board_id'],
    ARRAY['updates', 'board', 'board_id'],
    ARRAY['activity_log', 'board', 'board_id'],
    ARRAY['column_values', 'item', 'item_id'],
    ARRAY['sprint_scope_changes', 'item', 'item_id'],
    ARRAY['item_fix_versions', 'item', 'item_id'],
    ARRAY['time_entries', 'item', 'item_id'],
    ARRAY['files', 'file_parent', 'board_id, item_id, update_id'],
    ARRAY['workspace_members', 'workspace', 'workspace_id'],
    ARRAY['team_members', 'team', 'team_id'],
    ARRAY['update_reactions', 'update', 'update_id'],
    ARRAY['update_bookmarks', 'update', 'update_id'],
    ARRAY['webhook_deliveries', 'webhook', 'webhook_id']
  ];
BEGIN
  FOREACH spec SLICE 1 IN ARRAY specs LOOP
    EXECUTE format('ALTER TABLE %I ADD COLUMN IF NOT EXISTS account_id uuid', spec[1]);
    EXECUTE format(
      'CREATE OR REPLACE TRIGGER %I BEFORE INSERT OR UPDATE OF %s ON %I FOR EACH ROW EXECUTE FUNCTION %I()',
      spec[1] || '_account_id', spec[3], spec[1], 'dayflow_account_from_' || spec[2]);
    -- Backfill through the trigger (touching the parent key re-derives it).
    EXECUTE format('UPDATE %I SET %s = %s WHERE account_id IS NULL', spec[1],
      split_part(spec[3], ',', 1), split_part(spec[3], ',', 1));
    -- files: user-level uploads (avatars) have no parent and no account.
    IF spec[1] <> 'files' THEN
      EXECUTE format('ALTER TABLE %I ALTER COLUMN account_id SET NOT NULL', spec[1]);
    END IF;
  END LOOP;
END $$;
--> statement-breakpoint

-- 2. Policies on every tenant table, enforced for the owner too.
DO $$
DECLARE
  t text;
  tenant_tables text[] := ARRAY[
    -- direct account_id
    'account_members', 'teams', 'invitations', 'workspaces', 'folders', 'boards',
    'automation_rules', 'domain_events', 'feedback', 'notifications', 'api_tokens',
    'webhooks', 'board_imports', 'board_exports', 'item_links', 'audit_log',
    'account_security_policies', 'account_settings', 'sso_connections', 'sso_domains', 'sso_login_states',
    'scim_tokens', 'scim_external_ids',
    -- denormalised above
    'items', 'groups', 'columns', 'board_views', 'board_members', 'board_team_members',
    'board_favorites', 'recent_visits', 'board_agile_settings', 'status_workflows',
    'sprints', 'item_ranks', 'releases', 'item_status_history', 'automation_runs',
    'updates', 'activity_log', 'column_values', 'sprint_scope_changes',
    'item_fix_versions', 'time_entries', 'workspace_members', 'team_members',
    'update_reactions', 'update_bookmarks', 'webhook_deliveries'
  ];
BEGIN
  FOREACH t IN ARRAY tenant_tables LOOP
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY', t);
    EXECUTE format('DROP POLICY IF EXISTS tenant_isolation ON %I', t);
    EXECUTE format('CREATE POLICY tenant_isolation ON %I USING (dayflow_rls_visible(account_id)) WITH CHECK (dayflow_rls_visible(account_id))', t);
    EXECUTE format('DROP POLICY IF EXISTS owner_maintenance ON %I', t);
    EXECUTE format('CREATE POLICY owner_maintenance ON %I TO CURRENT_USER USING (true) WITH CHECK (true)', t);
  END LOOP;

  -- files: tenant files, plus parentless user uploads (avatars, account_id null).
  ALTER TABLE files ENABLE ROW LEVEL SECURITY;
  ALTER TABLE files FORCE ROW LEVEL SECURITY;
  DROP POLICY IF EXISTS tenant_isolation ON files;
  CREATE POLICY tenant_isolation ON files
    USING (dayflow_rls_visible(account_id)
           OR (account_id IS NULL AND board_id IS NULL AND item_id IS NULL AND update_id IS NULL))
    WITH CHECK (dayflow_rls_visible(account_id)
           OR (account_id IS NULL AND board_id IS NULL AND item_id IS NULL AND update_id IS NULL));
  DROP POLICY IF EXISTS owner_maintenance ON files;
  CREATE POLICY owner_maintenance ON files TO CURRENT_USER USING (true) WITH CHECK (true);

  -- accounts: the row is the tenant itself.
  ALTER TABLE accounts ENABLE ROW LEVEL SECURITY;
  ALTER TABLE accounts FORCE ROW LEVEL SECURITY;
  DROP POLICY IF EXISTS tenant_isolation ON accounts;
  CREATE POLICY tenant_isolation ON accounts USING (dayflow_rls_visible(id)) WITH CHECK (dayflow_rls_visible(id));
  DROP POLICY IF EXISTS owner_maintenance ON accounts;
  CREATE POLICY owner_maintenance ON accounts TO CURRENT_USER USING (true) WITH CHECK (true);

  -- templates: account-authored rows are private; account_id null = shared gallery (read-only to tenants).
  ALTER TABLE templates ENABLE ROW LEVEL SECURITY;
  ALTER TABLE templates FORCE ROW LEVEL SECURITY;
  DROP POLICY IF EXISTS tenant_isolation ON templates;
  CREATE POLICY tenant_isolation ON templates
    USING (account_id IS NULL OR dayflow_rls_visible(account_id))
    WITH CHECK (dayflow_rls_visible(account_id));
  DROP POLICY IF EXISTS owner_maintenance ON templates;
  CREATE POLICY owner_maintenance ON templates TO CURRENT_USER USING (true) WITH CHECK (true);
END $$;
