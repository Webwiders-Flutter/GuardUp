# Database performance (Supabase Performance Advisor)

Migration `20261209000000_performance_advisor_fixes.sql` clears the Advisor's warnings without changing who can access what.

## Rules for new tables and policies

- Wrap per-query functions in a subquery: `(select auth.uid())`, `(select public.is_admin())`, `(select public.my_company_id())`. Without it Postgres calls them once per row. Functions that take a column, such as `can_manage_bodyguard(bodyguard_id)`, stay as they are.
- Keep **one permissive policy per table, role and action**. Join the cases with `OR` instead of adding a second policy.
- Do not use `FOR ALL` on a table that also has a separate read policy; write `INSERT`, `UPDATE` and `DELETE` policies.
- Name the roles (`TO authenticated`, `TO anon`). A policy without `TO` applies to every role.
- Index every foreign key column.
- Keep policy names under 64 characters; Postgres cuts longer names.

## Unused index notices

These are informational and are left in place. "Unused" only means no query has used the index since statistics were last reset, which is normal while tables are small. Review them again once there is real traffic.

## Check

```bash
supabase db advisors --linked --type performance
```
