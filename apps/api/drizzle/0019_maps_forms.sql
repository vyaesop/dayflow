ALTER TYPE "public"."column_type" ADD VALUE 'geo';--> statement-breakpoint
ALTER TYPE "public"."view_type" ADD VALUE 'map';--> statement-breakpoint
ALTER TYPE "public"."view_type" ADD VALUE 'form';--> statement-breakpoint
CREATE TABLE "board_forms" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"account_id" uuid NOT NULL,
	"board_id" uuid NOT NULL,
	"view_id" uuid NOT NULL,
	"token" text NOT NULL,
	"config" jsonb DEFAULT '{}'::jsonb NOT NULL,
	"is_open" boolean DEFAULT true NOT NULL,
	"closes_at" timestamp with time zone,
	"require_sign_in" boolean DEFAULT false NOT NULL,
	"submission_count" integer DEFAULT 0 NOT NULL,
	"last_submitted_at" timestamp with time zone,
	"bucket_tokens" double precision,
	"bucket_refilled_at" timestamp with time zone,
	"created_by_user_id" uuid,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "rate_limit_buckets" (
	"key" text PRIMARY KEY NOT NULL,
	"tokens" double precision NOT NULL,
	"refilled_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
ALTER TABLE "account_settings" ADD COLUMN "maps" jsonb DEFAULT '{}'::jsonb NOT NULL;--> statement-breakpoint
ALTER TABLE "board_forms" ADD CONSTRAINT "board_forms_account_id_accounts_id_fk" FOREIGN KEY ("account_id") REFERENCES "public"."accounts"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_forms" ADD CONSTRAINT "board_forms_board_id_boards_id_fk" FOREIGN KEY ("board_id") REFERENCES "public"."boards"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_forms" ADD CONSTRAINT "board_forms_view_id_board_views_id_fk" FOREIGN KEY ("view_id") REFERENCES "public"."board_views"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_forms" ADD CONSTRAINT "board_forms_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
CREATE UNIQUE INDEX "board_forms_token_idx" ON "board_forms" USING btree ("token");--> statement-breakpoint
CREATE UNIQUE INDEX "board_forms_view_idx" ON "board_forms" USING btree ("view_id");--> statement-breakpoint
CREATE INDEX "board_forms_account_idx" ON "board_forms" USING btree ("account_id");--> statement-breakpoint
CREATE INDEX "rate_limit_buckets_refilled_idx" ON "rate_limit_buckets" USING btree ("refilled_at");--> statement-breakpoint
-- Row-level security (docs/security/tenant-isolation.md): board_forms is tenant data.
-- The unauthenticated share-token lookup runs under withRlsBypass('forms.public-token').
ALTER TABLE "board_forms" ENABLE ROW LEVEL SECURITY;--> statement-breakpoint
ALTER TABLE "board_forms" FORCE ROW LEVEL SECURITY;--> statement-breakpoint
CREATE POLICY tenant_isolation ON "board_forms" USING (dayflow_rls_visible(account_id)) WITH CHECK (dayflow_rls_visible(account_id));--> statement-breakpoint
CREATE POLICY owner_maintenance ON "board_forms" TO CURRENT_USER USING (true) WITH CHECK (true);
