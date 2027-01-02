-- Search prerequisites. Must run before the schema migration that adds the
-- generated search_vector columns and the trigram indexes.
CREATE EXTENSION IF NOT EXISTS pg_trgm;--> statement-breakpoint
CREATE EXTENSION IF NOT EXISTS unaccent;--> statement-breakpoint
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_ts_config WHERE cfgname = 'dayflow_search') THEN
    -- `simple` (no stemming, no stop words: board content is multilingual)
    -- with accents folded away, so "cafe" matches "Café".
    CREATE TEXT SEARCH CONFIGURATION dayflow_search (COPY = simple);
    ALTER TEXT SEARCH CONFIGURATION dayflow_search
      ALTER MAPPING FOR hword, hword_part, word WITH unaccent, simple;
  END IF;
END
$$;
