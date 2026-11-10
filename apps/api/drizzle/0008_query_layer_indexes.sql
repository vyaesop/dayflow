ALTER TABLE "boards" ADD COLUMN "search_vector" "tsvector" GENERATED ALWAYS AS (setweight(to_tsvector('dayflow_search'::regconfig, coalesce("name", '')), 'A') || setweight(to_tsvector('dayflow_search'::regconfig, coalesce("description", '')), 'B')) STORED;--> statement-breakpoint
ALTER TABLE "items" ADD COLUMN "search_vector" "tsvector" GENERATED ALWAYS AS (to_tsvector('dayflow_search'::regconfig, "name")) STORED;--> statement-breakpoint
ALTER TABLE "updates" ADD COLUMN "search_vector" "tsvector" GENERATED ALWAYS AS (to_tsvector('dayflow_search'::regconfig, "body_text")) STORED;--> statement-breakpoint
CREATE INDEX "user_profiles_full_name_trgm_idx" ON "user_profiles" USING gin ("full_name" gin_trgm_ops);--> statement-breakpoint
CREATE INDEX "boards_search_idx" ON "boards" USING gin ("search_vector");--> statement-breakpoint
CREATE INDEX "boards_name_trgm_idx" ON "boards" USING gin ("name" gin_trgm_ops);--> statement-breakpoint
CREATE INDEX "column_values_value_gin_idx" ON "column_values" USING gin ("value" jsonb_path_ops);--> statement-breakpoint
CREATE INDEX "column_values_date_idx" ON "column_values" USING btree ("column_id",(("value" ->> 'date') collate "C"));--> statement-breakpoint
CREATE INDEX "column_values_text_search_idx" ON "column_values" USING gin (to_tsvector('dayflow_search'::regconfig, ("value" ->> 'text'))) WHERE "value" ? 'text';--> statement-breakpoint
CREATE INDEX "items_live_group_position_idx" ON "items" USING btree ("board_id","group_id","position","id") WHERE "parent_item_id" is null and "archived_at" is null and "trashed_at" is null;--> statement-breakpoint
CREATE INDEX "items_search_idx" ON "items" USING gin ("search_vector");--> statement-breakpoint
CREATE INDEX "items_name_trgm_idx" ON "items" USING gin ("name" gin_trgm_ops);--> statement-breakpoint
CREATE INDEX "files_board_idx" ON "files" USING btree ("board_id");--> statement-breakpoint
CREATE INDEX "files_name_trgm_idx" ON "files" USING gin ("file_name" gin_trgm_ops);--> statement-breakpoint
CREATE INDEX "updates_search_idx" ON "updates" USING gin ("search_vector");