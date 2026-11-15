CREATE TABLE "installed_packs" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"account_id" uuid NOT NULL,
	"pack_id" text NOT NULL,
	"name" text NOT NULL,
	"version" text NOT NULL,
	"manifest" jsonb NOT NULL,
	"mapping" jsonb DEFAULT '{}'::jsonb NOT NULL,
	"installed_by_user_id" uuid,
	"installed_at" timestamp with time zone DEFAULT now() NOT NULL,
	"upgraded_by_user_id" uuid,
	"upgraded_at" timestamp with time zone
);
--> statement-breakpoint
ALTER TABLE "installed_packs" ADD CONSTRAINT "installed_packs_account_id_accounts_id_fk" FOREIGN KEY ("account_id") REFERENCES "public"."accounts"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "installed_packs" ADD CONSTRAINT "installed_packs_installed_by_user_id_users_id_fk" FOREIGN KEY ("installed_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "installed_packs" ADD CONSTRAINT "installed_packs_upgraded_by_user_id_users_id_fk" FOREIGN KEY ("upgraded_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
CREATE UNIQUE INDEX "installed_packs_account_pack_uq" ON "installed_packs" USING btree ("account_id","pack_id");--> statement-breakpoint
CREATE INDEX "installed_packs_account_idx" ON "installed_packs" USING btree ("account_id");--> statement-breakpoint
-- Row-level security (same pattern as 0014_row_level_security).
ALTER TABLE "installed_packs" ENABLE ROW LEVEL SECURITY;--> statement-breakpoint
ALTER TABLE "installed_packs" FORCE ROW LEVEL SECURITY;--> statement-breakpoint
CREATE POLICY tenant_isolation ON "installed_packs" USING (dayflow_rls_visible(account_id)) WITH CHECK (dayflow_rls_visible(account_id));--> statement-breakpoint
CREATE POLICY owner_maintenance ON "installed_packs" TO CURRENT_USER USING (true) WITH CHECK (true);
