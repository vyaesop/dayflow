ALTER TYPE "public"."activity_event" ADD VALUE 'file_version_added';--> statement-breakpoint
ALTER TYPE "public"."activity_event" ADD VALUE 'file_version_restored';--> statement-breakpoint
CREATE TABLE "file_versions" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"file_id" uuid NOT NULL,
	"version_number" integer NOT NULL,
	"storage_key" text NOT NULL,
	"file_name" text NOT NULL,
	"mime_type" text NOT NULL,
	"size_bytes" integer NOT NULL,
	"checksum_sha256" text,
	"uploaded_by_user_id" uuid,
	"change_note" text,
	"restored_from_version_number" integer,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
ALTER TABLE "files" ADD COLUMN "current_version_id" uuid;--> statement-breakpoint
ALTER TABLE "files" ADD COLUMN "current_version_number" integer DEFAULT 1 NOT NULL;--> statement-breakpoint
ALTER TABLE "files" ADD COLUMN "locked_by_user_id" uuid;--> statement-breakpoint
ALTER TABLE "files" ADD COLUMN "locked_at" timestamp with time zone;--> statement-breakpoint
ALTER TABLE "files" ADD COLUMN "lock_expires_at" timestamp with time zone;--> statement-breakpoint
ALTER TABLE "file_versions" ADD CONSTRAINT "file_versions_file_id_files_id_fk" FOREIGN KEY ("file_id") REFERENCES "public"."files"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "file_versions" ADD CONSTRAINT "file_versions_uploaded_by_user_id_users_id_fk" FOREIGN KEY ("uploaded_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
CREATE UNIQUE INDEX "file_versions_file_number_uq" ON "file_versions" USING btree ("file_id","version_number");--> statement-breakpoint
CREATE INDEX "file_versions_storage_key_idx" ON "file_versions" USING btree ("storage_key");--> statement-breakpoint
ALTER TABLE "files" ADD CONSTRAINT "files_locked_by_user_id_users_id_fk" FOREIGN KEY ("locked_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint

-- RLS (see 0014 and docs/security/tenant-isolation.md): account_id is copied
-- from the parent file by a trigger; parentless files (avatars) have none.
ALTER TABLE "file_versions" ADD COLUMN IF NOT EXISTS "account_id" uuid;--> statement-breakpoint
CREATE OR REPLACE FUNCTION dayflow_account_from_file() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.account_id := (SELECT f.account_id FROM files f WHERE f.id = NEW.file_id);
  RETURN NEW;
END $$;
--> statement-breakpoint
CREATE OR REPLACE TRIGGER file_versions_account_id BEFORE INSERT OR UPDATE OF file_id ON file_versions
  FOR EACH ROW EXECUTE FUNCTION dayflow_account_from_file();
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "file_versions_account_idx" ON "file_versions" ("account_id");--> statement-breakpoint

-- backfill:start — every pre-versioning file becomes version 1 of itself (idempotent).
INSERT INTO file_versions (file_id, version_number, storage_key, file_name, mime_type, size_bytes, uploaded_by_user_id, created_at)
  SELECT f.id, 1, f.storage_key, f.file_name, f.mime_type, f.size_bytes, f.uploaded_by_user_id, f.created_at
  FROM files f
  WHERE NOT EXISTS (SELECT 1 FROM file_versions v WHERE v.file_id = f.id);
--> statement-breakpoint
UPDATE files f SET current_version_id = v.id, current_version_number = v.version_number
  FROM file_versions v
  WHERE f.current_version_id IS NULL AND v.file_id = f.id AND v.version_number = 1;
-- backfill:end
--> statement-breakpoint

ALTER TABLE file_versions ENABLE ROW LEVEL SECURITY;--> statement-breakpoint
ALTER TABLE file_versions FORCE ROW LEVEL SECURITY;--> statement-breakpoint
DROP POLICY IF EXISTS tenant_isolation ON file_versions;--> statement-breakpoint
-- Tenant versions, plus versions of parentless user uploads (visible exactly when the file is).
CREATE POLICY tenant_isolation ON file_versions
  USING (dayflow_rls_visible(account_id)
         OR (account_id IS NULL AND EXISTS (SELECT 1 FROM files f WHERE f.id = file_versions.file_id AND f.account_id IS NULL)))
  WITH CHECK (dayflow_rls_visible(account_id)
         OR (account_id IS NULL AND EXISTS (SELECT 1 FROM files f WHERE f.id = file_versions.file_id AND f.account_id IS NULL)));--> statement-breakpoint
DROP POLICY IF EXISTS owner_maintenance ON file_versions;--> statement-breakpoint
CREATE POLICY owner_maintenance ON file_versions TO CURRENT_USER USING (true) WITH CHECK (true);
