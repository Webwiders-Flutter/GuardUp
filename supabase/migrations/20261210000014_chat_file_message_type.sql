-- ==============================================================================
-- MIGRATION: FILE message type
--
-- Kept apart from 20261210000015_chat_files.sql: PostgreSQL requires
-- ALTER TYPE ... ADD VALUE to be committed before the value is used in a
-- constraint (SQLSTATE 55P04).
-- ==============================================================================

ALTER TYPE public.message_type ADD VALUE IF NOT EXISTS 'FILE';
