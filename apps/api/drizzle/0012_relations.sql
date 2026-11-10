CREATE TYPE "public"."item_link_kind" AS ENUM('blocks', 'relates_to', 'duplicates', 'clones', 'parent', 'connect');--> statement-breakpoint
ALTER TYPE "public"."column_type" ADD VALUE 'dependency';--> statement-breakpoint
ALTER TYPE "public"."column_type" ADD VALUE 'connect_boards';--> statement-breakpoint
ALTER TYPE "public"."column_type" ADD VALUE 'mirror';--> statement-breakpoint
ALTER TYPE "public"."column_type" ADD VALUE 'formula';--> statement-breakpoint
ALTER TYPE "public"."column_type" ADD VALUE 'time_tracking';--> statement-breakpoint
ALTER TYPE "public"."column_type" ADD VALUE 'progress';--> statement-breakpoint
CREATE TABLE "item_links" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"account_id" uuid NOT NULL,
	"kind" "item_link_kind" NOT NULL,
	"source_item_id" uuid NOT NULL,
	"target_item_id" uuid NOT NULL,
	"column_id" uuid,
	"created_by_user_id" uuid,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "time_entries" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"item_id" uuid NOT NULL,
	"column_id" uuid NOT NULL,
	"user_id" uuid NOT NULL,
	"started_at" timestamp with time zone NOT NULL,
	"ended_at" timestamp with time zone,
	"note" text,
	"source" text DEFAULT 'timer' NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
ALTER TABLE "item_links" ADD CONSTRAINT "item_links_account_id_accounts_id_fk" FOREIGN KEY ("account_id") REFERENCES "public"."accounts"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_links" ADD CONSTRAINT "item_links_source_item_id_items_id_fk" FOREIGN KEY ("source_item_id") REFERENCES "public"."items"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_links" ADD CONSTRAINT "item_links_target_item_id_items_id_fk" FOREIGN KEY ("target_item_id") REFERENCES "public"."items"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_links" ADD CONSTRAINT "item_links_column_id_columns_id_fk" FOREIGN KEY ("column_id") REFERENCES "public"."columns"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_links" ADD CONSTRAINT "item_links_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "time_entries" ADD CONSTRAINT "time_entries_item_id_items_id_fk" FOREIGN KEY ("item_id") REFERENCES "public"."items"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "time_entries" ADD CONSTRAINT "time_entries_column_id_columns_id_fk" FOREIGN KEY ("column_id") REFERENCES "public"."columns"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "time_entries" ADD CONSTRAINT "time_entries_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "item_links_source_idx" ON "item_links" USING btree ("source_item_id","kind");--> statement-breakpoint
CREATE INDEX "item_links_target_idx" ON "item_links" USING btree ("target_item_id","kind");--> statement-breakpoint
CREATE INDEX "item_links_column_idx" ON "item_links" USING btree ("column_id");--> statement-breakpoint
CREATE UNIQUE INDEX "item_links_typed_uq" ON "item_links" USING btree ("kind","source_item_id","target_item_id") WHERE "item_links"."column_id" is null;--> statement-breakpoint
CREATE UNIQUE INDEX "item_links_connect_uq" ON "item_links" USING btree ("column_id","source_item_id","target_item_id") WHERE "item_links"."column_id" is not null;--> statement-breakpoint
CREATE UNIQUE INDEX "item_links_one_parent_uq" ON "item_links" USING btree ("target_item_id") WHERE "item_links"."kind" = 'parent';--> statement-breakpoint
CREATE INDEX "time_entries_item_column_idx" ON "time_entries" USING btree ("item_id","column_id");--> statement-breakpoint
CREATE INDEX "time_entries_user_idx" ON "time_entries" USING btree ("user_id");--> statement-breakpoint
CREATE UNIQUE INDEX "time_entries_one_running_uq" ON "time_entries" USING btree ("item_id","column_id","user_id") WHERE "time_entries"."ended_at" is null;