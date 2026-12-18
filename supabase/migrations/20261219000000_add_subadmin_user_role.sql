-- ==============================================================================
-- MIGRATION: SUBADMIN user role
--
-- A sub-admin is an admin-panel user whose access is limited by the permissions
-- of one admin role (see 20261219000001_admin_roles_and_permissions.sql and
-- documentation/admin_roles_and_permissions.md).
--
-- PostgreSQL cannot use a newly added enum value in the transaction that adds
-- it, so this migration only adds the value.
-- ==============================================================================

ALTER TYPE public.user_role ADD VALUE IF NOT EXISTS 'SUBADMIN';
