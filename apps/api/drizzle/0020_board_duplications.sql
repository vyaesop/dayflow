ALTER TYPE "public"."notification_type" ADD VALUE 'board_duplicated';--> statement-breakpoint
CREATE TABLE "board_duplications" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"account_id" uuid NOT NULL,
	"user_id" uuid NOT NULL,
	"source_board_id" uuid NOT NULL,
	"board_id" uuid NOT NULL,
	"workspace_id" uuid NOT NULL,
	"name" text NOT NULL,
	"mode" text NOT NULL,
	"status" text DEFAULT 'queued' NOT NULL,
	"phase" text,
	"total_items" integer DEFAULT 0 NOT NULL,
	"copied_items" integer DEFAULT 0 NOT NULL,
	"attempts" integer DEFAULT 0 NOT NULL,
	"failure_reason" text,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"started_at" timestamp with time zone,
	"completed_at" timestamp with time zone
);
--> statement-breakpoint
ALTER TABLE "board_duplications" ADD CONSTRAINT "board_duplications_account_id_accounts_id_fk" FOREIGN KEY ("account_id") REFERENCES "public"."accounts"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_duplications" ADD CONSTRAINT "board_duplications_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_duplications" ADD CONSTRAINT "board_duplications_source_board_id_boards_id_fk" FOREIGN KEY ("source_board_id") REFERENCES "public"."boards"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "board_duplications_account_idx" ON "board_duplications" USING btree ("account_id","created_at");--> statement-breakpoint
-- Row-level security (docs/security/tenant-isolation.md): board_duplications is tenant data.
ALTER TABLE "board_duplications" ENABLE ROW LEVEL SECURITY;--> statement-breakpoint
ALTER TABLE "board_duplications" FORCE ROW LEVEL SECURITY;--> statement-breakpoint
CREATE POLICY tenant_isolation ON "board_duplications" USING (dayflow_rls_visible(account_id)) WITH CHECK (dayflow_rls_visible(account_id));--> statement-breakpoint
CREATE POLICY owner_maintenance ON "board_duplications" TO CURRENT_USER USING (true) WITH CHECK (true);--> statement-breakpoint
-- Bulk copies (board duplication) insert hundreds of thousands of child rows
-- with INSERT ... SELECT and supply account_id themselves. They announce it
-- with the transaction-local setting `dayflow.bulk_account_id`; an INSERT
-- whose account_id equals it skips the per-row parent lookup. RLS WITH CHECK
-- still pins account_id to the current account, and the bulk path only uses
-- parent ids it created in the same transaction. Every other insert/update
-- derives account_id from the parent exactly as before (0014).
CREATE OR REPLACE FUNCTION dayflow_account_from_board() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' AND NEW.account_id IS NOT NULL AND NEW.account_id::text = current_setting('dayflow.bulk_account_id', true) THEN
    RETURN NEW;
  END IF;
  NEW.account_id := (SELECT b.account_id FROM boards b WHERE b.id = NEW.board_id);
  RETURN NEW;
END $$;
--> statement-breakpoint
CREATE OR REPLACE FUNCTION dayflow_account_from_item() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' AND NEW.account_id IS NOT NULL AND NEW.account_id::text = current_setting('dayflow.bulk_account_id', true) THEN
    RETURN NEW;
  END IF;
  NEW.account_id := (SELECT i.account_id FROM items i WHERE i.id = NEW.item_id);
  RETURN NEW;
END $$;
