-- Automatic in-app reminders. No email/push provider and no sample transactions.
begin;
create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;

alter table public.notifications
 add column reminder_kind text check(reminder_kind in ('return_due','return_overdue','followup_due','followup_overdue')),
 add column related_id uuid,
 add column reminder_key text unique,
 add constraint reminder_metadata_complete check (
   (reminder_kind is null and related_id is null and reminder_key is null)
   or (reminder_kind is not null and related_id is not null and reminder_key is not null)
 );
create index loans_received_due_idx on public.loans(end_at) where status='received' and returned_at is null;
create index followups_unanswered_due_idx on public.followups(due_at) where answered_at is null;

-- Scheduled by postgres only. The caller cannot forge notification records via REST.
-- A unique reminder_key makes execution idempotent even during retries/concurrent runs.
create function private.dispatch_reminders(p_now timestamptz default now())
returns integer
language plpgsql security invoker set search_path='' as $$
declare sent integer;
begin
 insert into public.notifications(user_id,title,body,reminder_kind,related_id,reminder_key,created_at)
 select l.user_id,
    case when l.end_at<=p_now then 'Phụ kiện đã quá hạn hoàn trả' else 'Sắp đến hạn hoàn trả phụ kiện' end,
    a.name||' ('||a.code||') — hạn trả '||to_char(l.end_at at time zone 'Asia/Ho_Chi_Minh','HH24:MI DD/MM/YYYY')||'. '||
      case when l.end_at<=p_now then 'Vui lòng liên hệ đội vận hành để hoàn trả sớm.' else 'Hãy chuẩn bị hoàn trả theo lịch đã xác nhận.' end,
    case when l.end_at<=p_now then 'return_overdue' else 'return_due' end,
    l.id, 'loan:'||l.id::text||case when l.end_at<=p_now then ':overdue' else ':due24h' end,p_now
 from public.loans l join public.assets a on a.id=l.asset_id
 where l.status='received' and l.returned_at is null and l.end_at<=p_now+interval '24 hours'
 union all
 select f.user_id,
    case when f.due_at<=p_now-interval '3 days' then 'Nhắc lại phản hồi ' else 'Đến hạn phản hồi ' end||f.day_number::text||' ngày',
    a.name||' ('||a.code||') — mốc phản hồi '||f.day_number::text||' ngày, hạn '||
    to_char(f.due_at at time zone 'Asia/Ho_Chi_Minh','HH24:MI DD/MM/YYYY')||
    '. Hãy mở mục Phản hồi 7/30 ngày trong tài khoản để ghi nhận tình trạng sử dụng.',
    case when f.due_at<=p_now-interval '3 days' then 'followup_overdue' else 'followup_due' end,
    f.id, 'followup:'||f.id::text||case when f.due_at<=p_now-interval '3 days' then ':overdue3d' else ':due' end,p_now
 from public.followups f join public.direct_matches m on m.id=f.match_id and m.status='transferred'
 join public.assets a on a.id=m.asset_id
 where f.answered_at is null and f.due_at<=p_now
 on conflict(reminder_key) do nothing;
 get diagnostics sent = row_count;
 return sent;
end $$;
revoke all on function private.dispatch_reminders(timestamptz) from public,anon,authenticated;
grant execute on function private.dispatch_reminders(timestamptz) to postgres;

-- Run immediately at deployment, then check every five minutes. No changes to
-- transactional state or impact KPI; each deadline phase only sends one notice.
select private.dispatch_reminders();
select cron.schedule('reconnect-automatic-reminders','*/5 * * * *','select private.dispatch_reminders();');
commit;
