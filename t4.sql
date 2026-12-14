\pset footer off
insert into bodyguards(id) values ('00000000-0000-0000-0000-00000000000a');
create function s() returns jsonb language sql as 'select ''[{"date":"2026-12-14","start_time":"10:00","end_time":"19:00"}]''::jsonb';
select 'before fix' t, count(*) from bodyguards_available_for_slots(s());
\i /Users/aman/Projects/WW/Projects/GuardUp/supabase/migrations/20261214000004_slot_search_uses_default_hours.sql
select 'after fix' t, count(*) from bodyguards_available_for_slots(s());
