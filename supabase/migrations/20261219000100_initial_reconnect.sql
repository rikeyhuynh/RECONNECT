-- RE:CONNECT: real inventory and traceable transaction lifecycle.
begin;
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon,authenticated;
create table private.staff_emails(email text primary key check(email=lower(email)));
revoke all on private.staff_emails from public,anon,authenticated;
alter table private.staff_emails enable row level security;
create or replace function private.is_staff() returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from auth.users u join private.staff_emails s on lower(u.email)=s.email
  where u.id=auth.uid() and u.email_confirmed_at is not null);
$$;
revoke all on function private.is_staff() from public;
grant execute on function private.is_staff() to anon,authenticated;
create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 display_name text not null default '' check(char_length(display_name)<=100),
 student_code text not null default '' check(char_length(student_code)<=40),
 email text not null default '',
 created_at timestamptz not null default now()
);
create sequence private.asset_code_seq start 1;
create table public.assets (
 id uuid primary key default gen_random_uuid(),
 code text unique not null,
 name text not null check(char_length(name) between 1 and 120),
 category text not null check(category in ('HDMI','VGA','LAN','USB','Chuột có dây','Bàn phím có dây','Đầu chuyển thụ động','Đầu đọc thẻ')),
 specs text not null check(char_length(specs) between 1 and 300),
 condition_notes text not null default '',
 route text not null check(route in ('shared','direct')),
 state text not null default 'pending_qc' check(state in ('pending_qc','ready','reserved','borrowed','quarantined','transferred')),
 published boolean not null default false,
 image_path text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table public.contributions (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id),
 route text not null check(route in ('shared','direct')),
 name text not null check(char_length(name) between 1 and 120),
 category text not null check(category in ('HDMI','VGA','LAN','USB','Chuột có dây','Bàn phím có dây','Đầu chuyển thụ động','Đầu đọc thẻ')),
 specs text not null check(char_length(specs) between 1 and 300),
 condition_notes text not null default '',
 image_path text,
 rights_confirmed boolean not null check(rights_confirmed),
 status text not null default 'submitted' check(status in ('submitted','accepted','rejected')),
 asset_id uuid unique references public.assets(id),
 decision_note text,
 created_at timestamptz not null default now()
);
create table public.loans (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id),
 asset_id uuid not null references public.assets(id),
 start_at timestamptz not null,
 end_at timestamptz not null check(end_at>start_at and end_at-start_at<=interval '7 days'),
 purpose text not null,
 would_buy_new boolean not null default false,
 status text not null default 'requested' check(status in ('requested','approved','received','returned_pending_qc','completed','rejected','cancelled')),
 appointment text,
 decision_note text,
 received_at timestamptz,
 returned_at timestamptz,
 avoided_purchase boolean,
 feedback_at timestamptz,
 created_at timestamptz not null default now()
);
create unique index loan_one_active_per_asset on public.loans(asset_id) where status in ('approved','received');
create table public.direct_requests (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id),
 category text not null check(category in ('HDMI','VGA','LAN','USB','Chuột có dây','Bàn phím có dây','Đầu chuyển thụ động','Đầu đọc thẻ')),
 specs text not null check(char_length(specs) between 1 and 300),
 purpose text not null,
 needed_by date not null,
 would_buy_new boolean not null default false,
 status text not null default 'open' check(status in ('open','matched','completed','cancelled')),
 created_at timestamptz not null default now()
);
create table public.direct_matches (
 id uuid primary key default gen_random_uuid(),
 request_id uuid not null references public.direct_requests(id),
 user_id uuid not null references public.profiles(id),
 asset_id uuid not null references public.assets(id),
 status text not null default 'matched' check(status in ('matched','recipient_confirmed','transferred','cancelled')),
 appointment text not null,
 compatibility_note text not null,
 recipient_confirmed_at timestamptz,
 donor_confirmed_at timestamptz,
 transferred_at timestamptz,
 created_at timestamptz not null default now()
);
create unique index match_one_active_per_asset on public.direct_matches(asset_id) where status in ('matched','recipient_confirmed');
create unique index match_one_active_per_request on public.direct_matches(request_id) where status in ('matched','recipient_confirmed','transferred');
create table public.followups (
 id uuid primary key default gen_random_uuid(),
 match_id uuid not null references public.direct_matches(id),
 user_id uuid not null references public.profiles(id),
 day_number integer not null check(day_number in (7,30)),
 due_at timestamptz not null,
 answered_at timestamptz,
 still_using boolean,
 avoided_purchase boolean,
 notes text,
 unique(match_id,day_number)
);
create table public.qc_checks (
 id uuid primary key default gen_random_uuid(),
 asset_id uuid not null references public.assets(id),
 staff_id uuid not null references public.profiles(id),
 passed boolean not null,
 appearance_ok boolean not null,
 functionality_ok boolean not null,
 safety_ok boolean not null,
 public_condition text not null,
 notes text not null,
 checked_at timestamptz not null default now()
);
create table public.activity_log (
 id bigint generated always as identity primary key,
 actor_id uuid references public.profiles(id),
 entity_type text not null,
 entity_id uuid,
 action text not null,
 occurred_at timestamptz not null default now()
);
create table public.notifications (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id),
 title text not null,
 body text not null,
 read_at timestamptz,
 created_at timestamptz not null default now()
);
create table public.support_tickets (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id),
 subject text not null,
 message text not null,
 status text not null default 'open' check(status in ('open','resolved')),
 reply text,
 created_at timestamptz not null default now()
);
create index loans_user_idx on public.loans(user_id,created_at desc);
create index loans_asset_idx on public.loans(asset_id);
create index assets_route_state_idx on public.assets(route,state,category);
create index contributions_user_idx on public.contributions(user_id,created_at desc);
create index direct_user_idx on public.direct_requests(user_id,created_at desc);
create index direct_category_idx on public.direct_requests(status,category);
create index matches_user_idx on public.direct_matches(user_id,created_at desc);
create index matches_request_idx on public.direct_matches(request_id);
create index matches_asset_idx on public.direct_matches(asset_id);
create index followups_user_due_idx on public.followups(user_id,due_at);
create index qc_asset_idx on public.qc_checks(asset_id,checked_at desc);
create index qc_staff_idx on public.qc_checks(staff_id);
create index log_actor_idx on public.activity_log(actor_id);
create index notifications_user_idx on public.notifications(user_id,created_at desc);
create index support_user_idx on public.support_tickets(user_id,created_at desc);

-- Exposed tables have explicit read grants only; all writes go through guarded RPCs.
do $$ declare t text; begin
 foreach t in array array['profiles','assets','contributions','loans','direct_requests','direct_matches','followups','qc_checks','activity_log','notifications','support_tickets'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('revoke all on public.%I from public,anon,authenticated',t);
  execute format('grant select on public.%I to authenticated',t);
 end loop;
end $$;
grant select on public.assets to anon;
create policy assets_read on public.assets for select to anon,authenticated using (published or (select private.is_staff()));
create policy profiles_read on public.profiles for select to authenticated using ((select auth.uid())=id or (select private.is_staff()));
do $$ declare t text;begin
 foreach t in array array['contributions','loans','direct_requests','direct_matches','followups','notifications','support_tickets'] loop
   execute format('create policy own_or_staff_read on public.%I for select to authenticated using ((select auth.uid())=user_id or (select private.is_staff()))',t);
 end loop;
end $$;
create policy assets_historical_read on public.assets for select to authenticated using (
 exists(select 1 from public.loans l where l.asset_id=assets.id and l.user_id=(select auth.uid())) or
 exists(select 1 from public.direct_matches m where m.asset_id=assets.id and m.user_id=(select auth.uid()))
);
create policy qc_staff_read on public.qc_checks for select to authenticated using ((select private.is_staff()));
create policy log_staff_read on public.activity_log for select to authenticated using ((select private.is_staff()));

create function private.on_user_created() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 insert into public.profiles(id,display_name,email) values(new.id,left(coalesce(new.raw_user_meta_data->>'display_name',''),100),coalesce(new.email,'')) on conflict(id) do nothing;
 return new;
end $$;
revoke all on function private.on_user_created() from public,anon,authenticated;
create trigger reconnect_user_created after insert on auth.users for each row execute function private.on_user_created();
create function private.notice(u uuid, t text, b text) returns void language sql set search_path='' as $$
 insert into public.notifications(user_id,title,body) values(u,t,b);
$$;
revoke all on function private.notice(uuid,text,text) from public,anon,authenticated;

-- File permissions. Contribution photos stay private until staff publishes their own asset image.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('contribution-photos','contribution-photos',false,5242880,array['image/jpeg','image/png','image/webp']),
 ('asset-photos','asset-photos',true,5242880,array['image/jpeg','image/png','image/webp']);
create policy rc_contribution_upload on storage.objects for insert to authenticated
 with check(bucket_id='contribution-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy rc_contribution_read on storage.objects for select to authenticated
 using(bucket_id='contribution-photos' and ((storage.foldername(name))[1]=(select auth.uid())::text or (select private.is_staff())));
create policy rc_asset_photo_upload on storage.objects for insert to authenticated
 with check(bucket_id='asset-photos' and (select private.is_staff()));
create policy rc_asset_photo_read on storage.objects for select to authenticated
 using(bucket_id='asset-photos' and (select private.is_staff()));

create function private.action(a text,p jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 u uuid:=auth.uid(); staff boolean; obj uuid; target uuid; subject uuid;
 x public.assets%rowtype; l public.loans%rowtype; dr public.direct_requests%rowtype;
 m public.direct_matches%rowtype; c public.contributions%rowtype; f public.followups%rowtype;
 st timestamptz; en timestamptz; ok boolean; img text; cat text; spec text; n text; rt text; note text;
begin
 if u is null or not exists(select 1 from auth.users where id=u and email_confirmed_at is not null) then raise exception 'Vui lòng đăng nhập bằng email đã xác thực.'; end if;
 staff:=private.is_staff();
 insert into public.profiles(id,email) select id,coalesce(email,'') from auth.users where id=u on conflict(id) do nothing;
 if a='profile_save' then
  n:=trim(coalesce(p->>'display_name','')); if n='' or char_length(n)>100 then raise exception 'Nhập họ tên hợp lệ.'; end if;
  update public.profiles set display_name=n,student_code=left(trim(coalesce(p->>'student_code','')),40),email=(select email from auth.users where id=u) where id=u;
  return jsonb_build_object('ok',true);
 end if;
 if not staff and not exists(select 1 from public.profiles where id=u and length(trim(display_name))>0 and length(trim(student_code))>0) and a not in ('read_notice','support_create') then raise exception 'Hoàn tất họ tên và mã sinh viên trước khi tham gia.'; end if;
 if a in ('asset_create','qc','loan_approve','loan_return','loan_reject','direct_match','direct_complete','direct_cancel_staff','contribution_review','support_reply') and not staff then raise exception 'Bạn không có quyền quản trị.'; end if;
 if a='asset_create' then
  img:=nullif(p->>'image_path',''); n:=trim(coalesce(p->>'name','')); cat:=p->>'category'; spec:=trim(coalesce(p->>'specs','')); rt:=p->>'route';
  if img is not null and not exists(select 1 from storage.objects where bucket_id='asset-photos' and name=img) then raise exception 'Ảnh chưa được tải lên danh mục.'; end if;
  insert into public.assets(code,name,category,specs,condition_notes,route,image_path)
  values('RC-'||lpad(nextval('private.asset_code_seq')::text,5,'0'),n,cat,spec,left(coalesce(p->>'condition_notes',''),500),rt,img) returning id into obj;
 elsif a='qc' then
  target:=(p->>'asset_id')::uuid;
  select * into x from public.assets where id=target for update;
  if not found or x.state not in ('pending_qc','quarantined') then raise exception 'Tài sản không ở trạng thái chờ kiểm tra.'; end if;
  ok:=coalesce((p->>'appearance_ok')::boolean,false) and coalesce((p->>'functionality_ok')::boolean,false) and coalesce((p->>'safety_ok')::boolean,false);
  note:=left(trim(coalesce(p->>'public_condition','')),500); if note='' then raise exception 'Ghi rõ tình trạng sau kiểm tra.'; end if;
  insert into public.qc_checks(asset_id,staff_id,passed,appearance_ok,functionality_ok,safety_ok,public_condition,notes)
  values(target,u,ok,coalesce((p->>'appearance_ok')::boolean,false),coalesce((p->>'functionality_ok')::boolean,false),coalesce((p->>'safety_ok')::boolean,false),note,left(coalesce(p->>'notes',''),1500)) returning id into obj;
  img:=nullif(p->>'image_path','');
  if img is not null and not exists(select 1 from storage.objects where bucket_id='asset-photos' and name=img) then raise exception 'Ảnh chưa được tải lên danh mục.'; end if;
  update public.assets set state=case when ok then 'ready' else 'quarantined' end,published=ok,condition_notes=note,image_path=coalesce(img,image_path),updated_at=now() where id=target;
  update public.loans set status='completed' where asset_id=target and status='returned_pending_qc';
 elsif a='loan_request' then
  target:=(p->>'asset_id')::uuid; st:=(p->>'start_at')::timestamptz; en:=(p->>'end_at')::timestamptz; 
  if st<now()-interval '10 minutes' or st>now()+interval '30 days' or en<=st or en-st>interval '7 days' then raise exception 'Chọn lịch hợp lệ trong 30 ngày, thời gian mượn tối đa 7 ngày.';end if;
  select * into x from public.assets where id=target and route='shared' and state='ready' and published for update;
  if not found then raise exception 'Phụ kiện hiện chưa sẵn sàng.'; end if;
  if exists(select 1 from public.loans where user_id=u and asset_id=target and status in ('requested','approved','received')) then raise exception 'Bạn đã có yêu cầu đang xử lý cho món này.';end if;
  n:=left(trim(coalesce(p->>'purpose','')),500); if n='' then raise exception 'Nhập mục đích sử dụng.';end if;
  insert into public.loans(user_id,asset_id,start_at,end_at,purpose,would_buy_new) values(u,target,st,en,n,coalesce((p->>'would_buy_new')::boolean,false)) returning id into obj;
 elsif a in ('loan_approve','loan_receive','loan_return','loan_cancel','loan_reject','loan_feedback') then
  target:=(p->>'id')::uuid; select * into l from public.loans where id=target for update;
  if not found or (not staff and l.user_id<>u) then raise exception 'Không tìm thấy yêu cầu hoặc không có quyền.';end if;
  if a='loan_approve' then
   if l.status<>'requested' or l.end_at<=now() then raise exception 'Yêu cầu không còn hợp lệ.';end if;
   select * into x from public.assets where id=l.asset_id for update;
   if x.state<>'ready' or x.route<>'shared' or not x.published then raise exception 'Món đồ đã được đặt hoặc cần QC.';end if;
   note:=left(trim(coalesce(p->>'appointment','')),1000); if note='' then raise exception 'Nhập hướng dẫn giao nhận riêng.';end if;
   update public.loans set status='approved',appointment=note where id=target;
   update public.assets set state='reserved',updated_at=now() where id=x.id;
   perform private.notice(l.user_id,'Yêu cầu mượn được duyệt','Xem lịch và hướng dẫn giao nhận trong tài khoản.');
  elsif a='loan_receive' then
   if l.status<>'approved' or (not staff and (now()<l.start_at-interval '2 hours' or now()>l.end_at)) then raise exception 'Chưa đến lịch nhận hoặc yêu cầu không hợp lệ.';end if;
   update public.loans set status='received',received_at=now() where id=target;
   update public.assets set state='borrowed',updated_at=now() where id=l.asset_id and state='reserved';
   perform private.notice(l.user_id,'Đã xác nhận nhận phụ kiện','Hoàn trả theo lịch đã đăng ký.');
  elsif a='loan_return' then
   if l.status<>'received' then raise exception 'Chỉ xác nhận trả khi đã nhận món.';end if;
   update public.loans set status='returned_pending_qc',returned_at=now() where id=target;
   update public.assets set state='pending_qc',published=false,updated_at=now() where id=l.asset_id;
   perform private.notice(l.user_id,'Đã hoàn trả phụ kiện','Cảm ơn bạn! Hãy phản hồi về quyết định mua mới sau khi sử dụng.');
  elsif a='loan_feedback' then
   if l.user_id<>u or l.returned_at is null or l.feedback_at is not null then raise exception 'Phản hồi chỉ thực hiện một lần sau khi hoàn trả.';end if;
   update public.loans set avoided_purchase=l.would_buy_new and coalesce((p->>'avoided_purchase')::boolean,false),feedback_at=now() where id=target;
  else
   if l.status not in ('requested','approved') then raise exception 'Không thể hủy ở trạng thái này.';end if;
   if l.status='approved' then update public.assets set state='ready',updated_at=now() where id=l.asset_id and state='reserved';end if;
   update public.loans set status=case when a='loan_reject' then 'rejected' else 'cancelled' end,decision_note=left(coalesce(p->>'note',''),500) where id=target;
   perform private.notice(l.user_id,'Yêu cầu đã kết thúc','Xem trạng thái và ghi chú trong tài khoản.');
  end if;
  obj:=target;
 elsif a='direct_request' then
  n:=left(trim(coalesce(p->>'purpose','')),500); if n='' then raise exception 'Nhập mục đích sử dụng.';end if;
  if (p->>'needed_by')::date < (now() at time zone 'Asia/Ho_Chi_Minh')::date then raise exception 'Ngày cần nhận không thể là ngày đã qua.';end if;
  insert into public.direct_requests(user_id,category,specs,purpose,needed_by,would_buy_new) values(u,p->>'category',trim(p->>'specs'),n,(p->>'needed_by')::date,coalesce((p->>'would_buy_new')::boolean,false)) returning id into obj;
 elsif a='direct_match' then
  target:=(p->>'request_id')::uuid; select * into dr from public.direct_requests where id=target for update;
  if not found or dr.status<>'open' then raise exception 'Yêu cầu không còn mở.';end if;
  select * into x from public.assets where id=(p->>'asset_id')::uuid for update;
  if not found or x.state<>'ready' or x.route<>'direct' or x.category<>dr.category or not x.published then raise exception 'Phụ kiện không còn phù hợp hoặc chưa đủ QC.';end if;
  note:=trim(coalesce(p->>'compatibility_note','')); n:=trim(coalesce(p->>'appointment',''));
  if note='' or n='' then raise exception 'Nhập xác nhận tương thích và lịch giao nhận.';end if;
  insert into public.direct_matches(request_id,user_id,asset_id,appointment,compatibility_note) values(dr.id,dr.user_id,x.id,left(n,1000),left(note,500)) returning id into obj;
  update public.direct_requests set status='matched' where id=dr.id;
  update public.assets set state='reserved',updated_at=now() where id=x.id;
  perform private.notice(dr.user_id,'Đã tìm thấy món phù hợp','Xem thông tin và xác nhận nhận chuyển giao trong tài khoản.');
 elsif a in ('direct_accept','direct_complete','direct_cancel','direct_cancel_staff') then
  target:=(p->>'id')::uuid; select * into m from public.direct_matches where id=target for update;
  if not found or (not staff and m.user_id<>u) then raise exception 'Không tìm thấy kết nối.';end if;
  if a='direct_accept' then
   if m.user_id<>u or m.status<>'matched' then raise exception 'Chỉ người nhận có thể xác nhận kết nối.';end if;
   update public.direct_matches set status='recipient_confirmed',recipient_confirmed_at=now() where id=target;
  elsif a='direct_complete' then
   if m.status<>'recipient_confirmed' or not coalesce((p->>'donor_confirmed')::boolean,false) or not coalesce((p->>'handover_confirmed')::boolean,false) then raise exception 'Cần xác nhận của người nhận, người chuyển giao và việc bàn giao thực tế.';end if;
   update public.direct_matches set status='transferred',donor_confirmed_at=now(),transferred_at=now() where id=target;
   update public.direct_requests set status='completed' where id=m.request_id;
   update public.assets set state='transferred',published=false,updated_at=now() where id=m.asset_id;
   insert into public.followups(match_id,user_id,day_number,due_at) values(target,m.user_id,7,now()+interval '7 days'),(target,m.user_id,30,now()+interval '30 days');
   perform private.notice(m.user_id,'Chuyển giao hoàn tất','Lịch phản hồi 7 ngày và 30 ngày đã được tạo.');
  else
   if m.status not in ('matched','recipient_confirmed') then raise exception 'Không thể hủy chuyển giao đã hoàn tất.';end if;
   update public.direct_matches set status='cancelled' where id=target;
   update public.direct_requests set status=case when staff then 'open' else 'cancelled' end where id=m.request_id;
   update public.assets set state='ready',updated_at=now() where id=m.asset_id and state='reserved';
  end if;
  obj:=target;
 elsif a='direct_request_cancel' then
  target:=(p->>'id')::uuid;
  update public.direct_requests set status='cancelled' where id=target and user_id=u and status='open';
  if not found then raise exception 'Yêu cầu không thể hủy.';end if; obj:=target;
 elsif a='followup' then
  target:=(p->>'id')::uuid;select * into f from public.followups where id=target and user_id=u for update;
  if not found or f.answered_at is not null or f.due_at>now() then raise exception 'Mốc phản hồi chưa đến hạn hoặc đã hoàn tất.';end if;
  if p->>'still_using' is null then raise exception 'Chọn tình trạng sử dụng.';end if;
  update public.followups set answered_at=now(),still_using=(p->>'still_using')::boolean,
    avoided_purchase=coalesce((p->>'avoided_purchase')::boolean,false) and (p->>'still_using')::boolean
        and exists(select 1 from public.direct_matches mm join public.direct_requests rr on rr.id=mm.request_id where mm.id=f.match_id and rr.would_buy_new),
    notes=left(coalesce(p->>'notes',''),1000) where id=target;obj:=target;
 elsif a='contribute' then
  if not coalesce((p->>'rights_confirmed')::boolean,false) then raise exception 'Xác nhận quyền sở hữu và đồng ý chuyển giao.';end if;
  img:=nullif(p->>'image_path','');
  if img is not null and (split_part(img,'/',1)<>u::text or not exists(select 1 from storage.objects where bucket_id='contribution-photos' and name=img)) then raise exception 'Ảnh không hợp lệ.';end if;
  insert into public.contributions(user_id,route,name,category,specs,condition_notes,image_path,rights_confirmed)
  values(u,p->>'route',trim(p->>'name'),p->>'category',trim(p->>'specs'),left(coalesce(p->>'condition_notes',''),500),img,true) returning id into obj;
 elsif a='contribution_review' then
  target:=(p->>'id')::uuid;select * into c from public.contributions where id=target for update;
  if not found or c.status<>'submitted' then raise exception 'Đề xuất đã được xử lý.';end if;
  note:=left(trim(coalesce(p->>'note','')),500);
  if coalesce((p->>'accept')::boolean,false) then
   if not coalesce((p->>'physical_received')::boolean,false) then raise exception 'Chỉ tiếp nhận khi đã nhận món và xác minh quyền sở hữu.';end if;
   insert into public.assets(code,name,category,specs,condition_notes,route) values('RC-'||lpad(nextval('private.asset_code_seq')::text,5,'0'),c.name,c.category,c.specs,c.condition_notes,c.route) returning id into obj;
   update public.contributions set status='accepted',asset_id=obj,decision_note=note where id=c.id;
   perform private.notice(c.user_id,'Đã tiếp nhận phụ kiện','Món đồ sẽ được kiểm tra trước khi lưu thông.');
  else
   if note='' then raise exception 'Ghi rõ lý do từ chối.';end if;
   update public.contributions set status='rejected',decision_note=note where id=c.id;
   perform private.notice(c.user_id,'Đã xem xét đề xuất đóng góp','Xem ghi chú trong tài khoản.');
   obj:=target;
  end if;
 elsif a='read_notice' then
  update public.notifications set read_at=coalesce(read_at,now()) where id=(p->>'id')::uuid and user_id=u;
  return jsonb_build_object('ok',true);
 elsif a='support_create' then
  n:=left(trim(coalesce(p->>'subject','')),120);note:=left(trim(coalesce(p->>'message','')),2000);
  if n='' or note='' then raise exception 'Điền tiêu đề và nội dung.';end if;
  insert into public.support_tickets(user_id,subject,message) values(u,n,note) returning id into obj;
 elsif a='support_reply' then
  target:=(p->>'id')::uuid;note:=left(trim(coalesce(p->>'reply','')),2000);if note='' then raise exception 'Nhập phản hồi.';end if;
  update public.support_tickets set status='resolved',reply=note where id=target returning user_id into subject;
  if not found then raise exception 'Không tìm thấy yêu cầu.';end if;
  perform private.notice(subject,'Yêu cầu hỗ trợ được phản hồi','Xem nội dung trong tài khoản.');obj:=target;
 else raise exception 'Thao tác không hợp lệ.'; end if;
 insert into public.activity_log(actor_id,entity_type,entity_id,action) values(u,split_part(a,'_',1),obj,a);
 return jsonb_build_object('ok',true,'id',obj);
end $$;
revoke all on function private.action(text,jsonb) from public,anon;
grant execute on function private.action(text,jsonb) to authenticated;
create function public.reconnect_action(action_name text,payload jsonb default '{}'::jsonb) returns jsonb
language sql security invoker set search_path='' as $$ select private.action(action_name,payload) $$;
revoke all on function public.reconnect_action(text,jsonb) from public,anon;
grant execute on function public.reconnect_action(text,jsonb) to authenticated;
create function public.reconnect_role() returns text language sql stable security invoker set search_path='' as $$
 select case when private.is_staff() then 'admin' when auth.uid() is not null then 'student' else 'guest' end
$$;
revoke all on function public.reconnect_role() from public;
grant execute on function public.reconnect_role() to authenticated;
create function private.impact() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
 'shared_completed',(select count(*) from public.loans where returned_at is not null),
 'direct_completed',(select count(*) from public.direct_matches where transferred_at is not null),
 'unique_assets',(select count(*) from (select asset_id from public.loans where returned_at is not null union select asset_id from public.direct_matches where transferred_at is not null) q),
 'beneficiaries',(select count(*) from (select user_id from public.loans where returned_at is not null union select user_id from public.direct_matches where transferred_at is not null) q),
 'repeat_assets',(select count(*) from (select asset_id from public.loans where returned_at is not null group by asset_id having count(*)>=2) q),
 'avoided_purchases',(select count(*) from public.loans where avoided_purchase and feedback_at is not null)+(select count(distinct match_id) from public.followups where avoided_purchase and answered_at is not null),
 'qc_checked',(select count(distinct asset_id) from public.qc_checks),
 'qc_passed',(select count(distinct asset_id) from public.qc_checks where passed),
 'on_time',(select count(*) from public.loans where returned_at is not null and returned_at<=end_at),
 'followup7_due',(select count(*) from public.followups where day_number=7 and due_at<=now()),
 'followup7_answered',(select count(*) from public.followups where day_number=7 and due_at<=now() and answered_at is not null),
 'followup30_due',(select count(*) from public.followups where day_number=30 and due_at<=now()),
 'followup30_answered',(select count(*) from public.followups where day_number=30 and due_at<=now() and answered_at is not null),
 'available_shared',(select count(*) from public.assets where route='shared' and state='ready' and published),
 'available_direct',(select count(*) from public.assets where route='direct' and state='ready' and published)
 );
$$;
revoke all on function private.impact() from public;grant execute on function private.impact() to anon,authenticated;
create function public.reconnect_impact() returns jsonb language sql stable security invoker set search_path='' as $$select private.impact()$$;
revoke all on function public.reconnect_impact() from public;grant execute on function public.reconnect_impact() to anon,authenticated;
commit;
