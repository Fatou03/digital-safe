ALTER TABLE IF EXISTS document ADD COLUMN IF NOT EXISTS visibility varchar(255);
ALTER TABLE IF EXISTS document ADD COLUMN IF NOT EXISTS visibility_roles varchar(255);
UPDATE document SET visibility = 'PRIVATE' WHERE visibility IS NULL;

