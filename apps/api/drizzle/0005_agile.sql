CREATE TYPE "public"."sprint_state" AS ENUM('planned', 'active', 'closed');--> statement-breakpoint
ALTER TYPE "public"."column_type" ADD VALUE 'sprint';--> statement-breakpoint
ALTER TYPE "public"."column_type" ADD VALUE 'item_type';--> statement-breakpoint
CREATE TABLE "board_agile_settings" (
	"board_id" uuid PRIMARY KEY NOT NULL,
	"sprints_enabled" boolean DEFAULT false NOT NULL,
	"sprint_column_id" uuid,
	"estimate_column_id" uuid,
	"item_type_column_id" uuid,
	"status_column_id" uuid,
	"item_types" jsonb DEFAULT '[]'::jsonb NOT NULL,
	"default_item_type_id" text,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "item_fix_versions" (
	"item_id" uuid NOT NULL,
	"release_id" uuid NOT NULL,
	"added_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "item_fix_versions_item_id_release_id_pk" PRIMARY KEY("item_id","release_id")
);
--> statement-breakpoint
CREATE TABLE "item_ranks" (
	"item_id" uuid PRIMARY KEY NOT NULL,
	"board_id" uuid NOT NULL,
	"rank" double precision NOT NULL
);
--> statement-breakpoint
CREATE TABLE "item_status_history" (
	"id" bigserial PRIMARY KEY NOT NULL,
	"board_id" uuid NOT NULL,
	"item_id" uuid NOT NULL,
	"column_id" uuid NOT NULL,
	"from_label_id" text,
	"to_label_id" text,
	"actor_user_id" uuid,
	"source" text DEFAULT 'write' NOT NULL,
	"activity_log_id" uuid,
	"changed_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "releases" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"board_id" uuid NOT NULL,
	"name" text NOT NULL,
	"description" text,
	"start_date" date,
	"release_date" date,
	"released" boolean DEFAULT false NOT NULL,
	"released_at" timestamp with time zone,
	"position" double precision NOT NULL,
	"created_by_user_id" uuid,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "sprint_scope_changes" (
	"id" bigserial PRIMARY KEY NOT NULL,
	"sprint_id" uuid NOT NULL,
	"item_id" uuid NOT NULL,
	"kind" text NOT NULL,
	"points" double precision,
	"previous_points" double precision,
	"actor_user_id" uuid,
	"at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "sprints" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"board_id" uuid NOT NULL,
	"name" text NOT NULL,
	"goal" text,
	"start_date" date,
	"end_date" date,
	"state" "sprint_state" DEFAULT 'planned' NOT NULL,
	"capacity_points" double precision,
	"position" double precision NOT NULL,
	"started_at" timestamp with time zone,
	"completed_at" timestamp with time zone,
	"committed" jsonb,
	"report" jsonb,
	"created_by_user_id" uuid,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "status_workflows" (
	"column_id" uuid PRIMARY KEY NOT NULL,
	"board_id" uuid NOT NULL,
	"config" jsonb DEFAULT '{}'::jsonb NOT NULL,
	"updated_by_user_id" uuid,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
ALTER TABLE "board_agile_settings" ADD CONSTRAINT "board_agile_settings_board_id_boards_id_fk" FOREIGN KEY ("board_id") REFERENCES "public"."boards"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_agile_settings" ADD CONSTRAINT "board_agile_settings_sprint_column_id_columns_id_fk" FOREIGN KEY ("sprint_column_id") REFERENCES "public"."columns"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_agile_settings" ADD CONSTRAINT "board_agile_settings_estimate_column_id_columns_id_fk" FOREIGN KEY ("estimate_column_id") REFERENCES "public"."columns"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_agile_settings" ADD CONSTRAINT "board_agile_settings_item_type_column_id_columns_id_fk" FOREIGN KEY ("item_type_column_id") REFERENCES "public"."columns"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "board_agile_settings" ADD CONSTRAINT "board_agile_settings_status_column_id_columns_id_fk" FOREIGN KEY ("status_column_id") REFERENCES "public"."columns"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_fix_versions" ADD CONSTRAINT "item_fix_versions_item_id_items_id_fk" FOREIGN KEY ("item_id") REFERENCES "public"."items"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_fix_versions" ADD CONSTRAINT "item_fix_versions_release_id_releases_id_fk" FOREIGN KEY ("release_id") REFERENCES "public"."releases"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_ranks" ADD CONSTRAINT "item_ranks_item_id_items_id_fk" FOREIGN KEY ("item_id") REFERENCES "public"."items"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_ranks" ADD CONSTRAINT "item_ranks_board_id_boards_id_fk" FOREIGN KEY ("board_id") REFERENCES "public"."boards"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_status_history" ADD CONSTRAINT "item_status_history_board_id_boards_id_fk" FOREIGN KEY ("board_id") REFERENCES "public"."boards"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_status_history" ADD CONSTRAINT "item_status_history_item_id_items_id_fk" FOREIGN KEY ("item_id") REFERENCES "public"."items"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_status_history" ADD CONSTRAINT "item_status_history_column_id_columns_id_fk" FOREIGN KEY ("column_id") REFERENCES "public"."columns"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "item_status_history" ADD CONSTRAINT "item_status_history_actor_user_id_users_id_fk" FOREIGN KEY ("actor_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "releases" ADD CONSTRAINT "releases_board_id_boards_id_fk" FOREIGN KEY ("board_id") REFERENCES "public"."boards"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "releases" ADD CONSTRAINT "releases_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "sprint_scope_changes" ADD CONSTRAINT "sprint_scope_changes_sprint_id_sprints_id_fk" FOREIGN KEY ("sprint_id") REFERENCES "public"."sprints"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "sprint_scope_changes" ADD CONSTRAINT "sprint_scope_changes_item_id_items_id_fk" FOREIGN KEY ("item_id") REFERENCES "public"."items"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "sprint_scope_changes" ADD CONSTRAINT "sprint_scope_changes_actor_user_id_users_id_fk" FOREIGN KEY ("actor_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "sprints" ADD CONSTRAINT "sprints_board_id_boards_id_fk" FOREIGN KEY ("board_id") REFERENCES "public"."boards"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "sprints" ADD CONSTRAINT "sprints_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "status_workflows" ADD CONSTRAINT "status_workflows_column_id_columns_id_fk" FOREIGN KEY ("column_id") REFERENCES "public"."columns"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "status_workflows" ADD CONSTRAINT "status_workflows_board_id_boards_id_fk" FOREIGN KEY ("board_id") REFERENCES "public"."boards"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "status_workflows" ADD CONSTRAINT "status_workflows_updated_by_user_id_users_id_fk" FOREIGN KEY ("updated_by_user_id") REFERENCES "public"."users"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "item_fix_versions_release_idx" ON "item_fix_versions" USING btree ("release_id");--> statement-breakpoint
CREATE INDEX "item_ranks_board_idx" ON "item_ranks" USING btree ("board_id","rank");--> statement-breakpoint
CREATE INDEX "item_status_history_item_idx" ON "item_status_history" USING btree ("item_id","column_id","changed_at");--> statement-breakpoint
CREATE INDEX "item_status_history_board_idx" ON "item_status_history" USING btree ("board_id","column_id","changed_at");--> statement-breakpoint
CREATE UNIQUE INDEX "item_status_history_activity_uq" ON "item_status_history" USING btree ("activity_log_id") WHERE "item_status_history"."activity_log_id" is not null;--> statement-breakpoint
CREATE UNIQUE INDEX "releases_board_name_uq" ON "releases" USING btree ("board_id","name");--> statement-breakpoint
CREATE INDEX "releases_board_idx" ON "releases" USING btree ("board_id");--> statement-breakpoint
CREATE INDEX "sprint_scope_changes_sprint_idx" ON "sprint_scope_changes" USING btree ("sprint_id","at");--> statement-breakpoint
CREATE INDEX "sprints_board_idx" ON "sprints" USING btree ("board_id","position");--> statement-breakpoint
CREATE UNIQUE INDEX "sprints_one_active_uq" ON "sprints" USING btree ("board_id") WHERE "sprints"."state" = 'active';--> statement-breakpoint
CREATE INDEX "status_workflows_board_idx" ON "status_workflows" USING btree ("board_id");--> statement-breakpoint
-- CUSTOM SQL (agile): backfill item_status_history from activity_log for status
-- changes made before history was recorded. Idempotent (activity_log_id is
-- unique) and never double-counts: only entries older than an item's first
-- recorded change on that column are imported.
INSERT INTO "item_status_history" ("board_id", "item_id", "column_id", "from_label_id", "to_label_id", "actor_user_id", "source", "activity_log_id", "changed_at")
SELECT a."board_id", a."item_id", c."id", a."payload"->'from'->>'labelId', a."payload"->'to'->>'labelId', a."actor_user_id", 'backfill', a."id", a."created_at"
FROM "activity_log" a
JOIN "columns" c ON c."id"::text = a."payload"->>'columnId' AND c."type" = 'status'
JOIN "items" i ON i."id" = a."item_id"
WHERE a."event" = 'column_value_changed'
  AND (a."payload"->'from'->>'labelId') IS DISTINCT FROM (a."payload"->'to'->>'labelId')
  AND NOT EXISTS (SELECT 1 FROM "item_status_history" h WHERE h."activity_log_id" = a."id")
  AND a."created_at" < COALESCE(
    (SELECT min(h."changed_at") FROM "item_status_history" h
      WHERE h."item_id" = a."item_id" AND h."column_id" = c."id" AND h."source" <> 'backfill'),
    'infinity'::timestamptz)
ON CONFLICT DO NOTHING;