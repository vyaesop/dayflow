CREATE TABLE "telegram_logins" (
	"id" text PRIMARY KEY NOT NULL,
	"nonce" text NOT NULL,
	"code_verifier" text NOT NULL,
	"return_to" text NOT NULL,
	"client_challenge" text NOT NULL,
	"telegram_sub" text,
	"full_name" text,
	"handoff_hash" text,
	"expires_at" timestamp with time zone NOT NULL,
	"consumed_at" timestamp with time zone,
	"exchanged_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
ALTER TABLE "users" ADD COLUMN "telegram_sub" text;--> statement-breakpoint
CREATE UNIQUE INDEX "telegram_logins_handoff_uq" ON "telegram_logins" USING btree ("handoff_hash");--> statement-breakpoint
CREATE INDEX "telegram_logins_expires_idx" ON "telegram_logins" USING btree ("expires_at");--> statement-breakpoint
CREATE UNIQUE INDEX "users_telegram_sub_uq" ON "users" USING btree ("telegram_sub");