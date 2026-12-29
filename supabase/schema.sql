-- TKT-R: قاعدة البيانات. شغّل الملف كاملًا مرة واحدة في Supabase > SQL Editor.
-- كل الجداول في مخطط خاص غير معروض للواجهة، والباب الوحيد هو الدالة public.tkt.
-- آمن لإعادة التشغيل: لا يحذف بيانات.

create schema if not exists tktr;
revoke all on schema tktr from public;

create table if not exists tktr.offices(
  id uuid primary key default gen_random_uuid(), name text not null check(length(name) between 2 and 120),
  phone text, address text, footer text, is_owner boolean not null default false,
  lock_date date, refund_days int not null default 30 check(refund_days between 1 and 365),
  created_at timestamptz not null default now());
create table if not exists tktr.members(
  user_id uuid primary key, office_id uuid not null references tktr.offices, full_name text not null, email text,
  role text not null check(role in('admin','accountant','cashier','refunds','entry','viewer')),
  active boolean not null default true, created_at timestamptz not null default now());
create table if not exists tktr.codes(
  code text primary key, kind text not null check(kind in('office','invite')), office_id uuid references tktr.offices,
  role text, label text, expires_at timestamptz not null, used_by uuid, used_at timestamptz, created_at timestamptz not null default now());
create table if not exists tktr.attempts(user_id uuid not null, at timestamptz not null default now());
create table if not exists tktr.counters(office_id uuid not null references tktr.offices, kind text not null, n int not null, primary key(office_id,kind));

create table if not exists tktr.accounts(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, code int not null,
  name text not null check(length(name) between 1 and 160),
  type text not null check(type in('customer','supplier','cash','bank','expense','system')),
  class text, sys text, phone text, email text, address text, note text, active boolean not null default true,
  op_id uuid, created_at timestamptz not null default now(),
  unique(office_id,code), unique(office_id,sys), unique(office_id,op_id));

create table if not exists tktr.hotels(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, name text not null check(length(name) between 1 and 160),
  city text, country text, stars int check(stars between 1 and 7), phone text, email text, contact text, note text, active boolean not null default true,
  op_id uuid, created_at timestamptz not null default now(), unique(office_id,op_id));
create table if not exists tktr.employees(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, account_id uuid not null references tktr.accounts,
  name text not null, job text, phone text, hired date, salary numeric(14,3) not null default 0 check(salary>=0), cur text not null default 'LYD',
  note text, active boolean not null default true, op_id uuid, created_at timestamptz not null default now(), unique(office_id,op_id));

create table if not exists tktr.invoices(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, no int not null, date date not null,
  customer_id uuid not null references tktr.accounts, to_name text, cur text not null, subtotal numeric(14,3) not null,
  discount numeric(14,3) not null default 0 check(discount>=0), total numeric(14,3) not null, note text, void boolean not null default false,
  op_id uuid, created_by uuid, created_at timestamptz not null default now(), unique(office_id,no), unique(office_id,op_id));

create table if not exists tktr.services(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, no int not null, date date not null,
  status text not null check(status in('new','change','refund','void')),
  type text not null check(type in('ticket','insurance','hotel','visa','car','misc')),
  supplier_id uuid not null references tktr.accounts, customer_id uuid not null references tktr.accounts,
  doc_no text, ref text, pax text not null, description text, route text, scope text, cabin text, pax_type text, gender text,
  supplier_cur text not null, customer_cur text not null, rate numeric(14,6) not null default 1 check(rate>0),
  base numeric(14,3) not null default 0, taxes jsonb not null default '[]', tax numeric(14,3) not null default 0,
  comm numeric(14,3) not null default 0, extra numeric(14,3) not null default 0, penalty numeric(14,3) not null default 0,
  cust_extra numeric(14,3) not null default 0, cust_discount numeric(14,3) not null default 0,
  due_supplier numeric(14,3) not null, due_customer numeric(14,3) not null,
  hotel_id uuid references tktr.hotels, check_in date, check_out date, rooms int, original_id uuid references tktr.services, invoice_id uuid references tktr.invoices, note text,
  op_id uuid, created_by uuid, created_at timestamptz not null default now(), unique(office_id,no), unique(office_id,op_id));

create table if not exists tktr.refunds(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, no int not null,
  service_id uuid not null references tktr.services, result_id uuid references tktr.services,
  stage text not null default 'requested' check(stage in('requested','submitted','approved','received','paid','rejected','cancelled')),
  kind text not null check(kind in('full','partial','tax')), date date not null, reason text,
  gross numeric(14,3) not null check(gross>=0), used numeric(14,3) not null default 0 check(used>=0),
  penalty numeric(14,3) not null default 0 check(penalty>=0), noshow numeric(14,3) not null default 0 check(noshow>=0),
  nonref numeric(14,3) not null default 0 check(nonref>=0), fee numeric(14,3) not null default 0 check(fee>=0),
  supplier_refund numeric(14,3) not null check(supplier_refund>=0), customer_refund numeric(14,3) not null check(customer_refund>=0),
  note text, op_id uuid, created_by uuid, created_at timestamptz not null default now(), closed_at timestamptz,
  unique(office_id,no), unique(office_id,op_id));
create table if not exists tktr.refund_events(
  id bigint generated always as identity primary key, office_id uuid not null, refund_id uuid not null references tktr.refunds,
  stage text not null, note text, by_name text, at timestamptz not null default now());

create table if not exists tktr.settlements(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, no int not null, date date not null,
  account_id uuid not null references tktr.accounts, cur text not null, amount numeric(14,3) not null, note text,
  op_id uuid, created_by uuid, created_at timestamptz not null default now(), unique(office_id,no), unique(office_id,op_id));

create table if not exists tktr.entries(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, no int not null, date date not null,
  kind text not null check(kind in('journal','service','receipt','payment','expense','deposit','withdraw','opening','discount')),
  doc_no text, statement text, credit_id uuid not null references tktr.accounts, debit_id uuid not null references tktr.accounts,
  credit numeric(14,3) not null check(credit>0), credit_cur text not null, debit numeric(14,3) not null check(debit>0), debit_cur text not null,
  service_id uuid references tktr.services, leg text, refund_id uuid references tktr.refunds, invoice_id uuid references tktr.invoices,
  settle_c uuid references tktr.settlements, settle_d uuid references tktr.settlements,
  reviewed boolean not null default false, void boolean not null default false, void_reason text,
  op_id uuid, created_by uuid, created_at timestamptz not null default now(),
  check(credit_id<>debit_id), unique(office_id,no), unique(office_id,op_id), unique(service_id,leg));
create table if not exists tktr.payroll(
  id uuid primary key default gen_random_uuid(), office_id uuid not null references tktr.offices, employee_id uuid not null references tktr.employees, month date not null,
  gross numeric(14,3) not null check(gross>0), bonus numeric(14,3) not null default 0 check(bonus>=0), deduction numeric(14,3) not null default 0 check(deduction>=0),
  advance numeric(14,3) not null default 0 check(advance>=0), net numeric(14,3) not null check(net>=0), cur text not null, note text, void boolean not null default false,
  op_id uuid, created_by uuid, created_at timestamptz not null default now(), unique(office_id,op_id));
create unique index if not exists payroll_once on tktr.payroll(employee_id,month) where not void;
alter table tktr.entries add column if not exists payroll_id uuid references tktr.payroll;
alter table tktr.entries add column if not exists method text;
alter table tktr.entries add column if not exists person text;
create table if not exists tktr.rates(
  id bigint generated always as identity primary key, office_id uuid not null references tktr.offices, cur text not null,
  rate numeric(14,6) not null check(rate>0), by_name text, at timestamptz not null default now());
create table if not exists tktr.audit(
  id bigint generated always as identity primary key, office_id uuid, user_id uuid, by_name text, tbl text, act text, row_id text,
  changes jsonb, at timestamptz not null default now());

create index if not exists s1 on tktr.services(office_id,date desc,no desc);
create index if not exists s2 on tktr.services(office_id,doc_no);
create index if not exists e1 on tktr.entries(office_id,date desc,no desc);
create index if not exists e2 on tktr.entries(credit_id); create index if not exists e3 on tktr.entries(debit_id);
create index if not exists r1 on tktr.refunds(office_id,stage); create index if not exists r2 on tktr.refunds(service_id);
create index if not exists a1 on tktr.audit(office_id,at desc);

-- قفل مباشر لكل الجداول: لا سياسات = لا وصول إلا عبر الدوال
do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname='tktr' loop
    execute format('alter table tktr.%I enable row level security',t);
  end loop; end $$;

-- ===== أدوات =====
create or replace function tktr.norm(t text) returns text language sql immutable set search_path=pg_catalog as
$$ select nullif(btrim(translate(t,'٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹٫٬','01234567890123456789.')),'') $$;
create or replace function tktr.num(p jsonb,k text) returns numeric language plpgsql immutable set search_path=pg_catalog as
$$ declare v text:=replace(coalesce(tktr.norm(p->>k),'0'),',',''); begin
  if v !~ '^-?[0-9]{1,11}(\.[0-9]+)?$' then raise exception 'قيمة رقمية غير صحيحة: %',left(v,30); end if; return v::numeric; end $$;
create or replace function tktr.day(p jsonb,k text) returns date language plpgsql stable set search_path=pg_catalog as
$$ declare v text:=tktr.norm(p->>k); begin if v is null then return null; end if;
  if v !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'التاريخ غير صحيح'; end if; return v::date;
  exception when datetime_field_overflow or invalid_datetime_format then raise exception 'التاريخ غير صحيح'; end $$;
create or replace function tktr.id(p jsonb,k text) returns uuid language plpgsql immutable set search_path=pg_catalog as
$$ begin return nullif(p->>k,'')::uuid; exception when invalid_text_representation then raise exception 'معرّف غير صحيح'; end $$;
create or replace function tktr.cur(p jsonb,k text) returns text language plpgsql immutable set search_path=pg_catalog as
$$ declare v text:=upper(coalesce(p->>k,'LYD')); begin
  if v not in('LYD','USD','EUR','TRY','TND','EGP','GBP','SAR','AED') then raise exception 'عملة غير مدعومة'; end if; return v; end $$;
create or replace function tktr.like_q(p jsonb) returns text language sql immutable set search_path=pg_catalog as
$$ select '%'||replace(replace(replace(coalesce(tktr.norm(p->>'q'),''),'\','\\'),'%','\%'),'_','\_')||'%' $$;
create or replace function tktr.oid() returns uuid language sql stable security definer set search_path=tktr,pg_temp as
$$ select office_id from members where user_id=auth.uid() and active $$;
create or replace function tktr.who() returns text language sql stable security definer set search_path=tktr,pg_temp as
$$ select full_name from members where user_id=auth.uid() $$;
create or replace function tktr.next_no(k text) returns int language sql security definer set search_path=tktr,pg_temp as
$$ insert into counters values(oid(),k,1) on conflict(office_id,kind) do update set n=counters.n+1 returning n $$;
create or replace function tktr.chk_date(d date) returns date language plpgsql stable security definer set search_path=tktr,pg_temp as
$$ declare l date; begin
  if d is null then raise exception 'اختر التاريخ'; end if;
  if d>current_date+366 or d<date '2000-01-01' then raise exception 'التاريخ خارج المدى المعقول'; end if;
  select lock_date into l from offices where id=oid();
  if d<=l then raise exception 'الفترة مقفلة حتى %. اختر تاريخًا بعدها',l; end if; return d; end $$;
create or replace function tktr.acc(i uuid,types text[]) returns uuid language plpgsql stable security definer set search_path=tktr,pg_temp as
$$ begin if not exists(select 1 from accounts where id=i and office_id=oid() and active and type=any(types)) then
  raise exception 'اختر حسابًا صحيحًا ومفعّلًا'; end if; return i; end $$;
create or replace function tktr.sys(k text) returns uuid language sql stable security definer set search_path=tktr,pg_temp as
$$ select id from accounts where office_id=oid() and sys=k $$;
create or replace function tktr.rnd_code() returns text language sql volatile set search_path=pg_catalog as
$$ select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789',1+(get_byte(b,i)%32),1),'') from
  (select decode(replace(gen_random_uuid()::text||gen_random_uuid()::text,'-',''),'hex') b) x, unnest(array[0,1,2,3,4,5,9,10,11,12,13,14]) i $$;

create or replace function tktr.audit_t() returns trigger language plpgsql security definer set search_path=tktr,pg_temp as $$
declare o jsonb:=case when tg_op='INSERT' then '{}' else to_jsonb(old) end; n jsonb:=to_jsonb(new); c jsonb;
begin
  select jsonb_object_agg(k,jsonb_build_array(o->k,v)) into c from jsonb_each(n) x(k,v) where o->k is distinct from v and v<>'null'::jsonb or (tg_op='UPDATE' and o->k is distinct from v);
  if tg_op='UPDATE' and c is null then return new; end if;
  insert into audit(office_id,user_id,by_name,tbl,act,row_id,changes)
  values(coalesce((n->>'office_id')::uuid,(n->>'id')::uuid),auth.uid(),coalesce(who(),n->>'full_name'),tg_table_name,lower(tg_op),coalesce(n->>'no',n->>'name',n->>'full_name'),case when tg_op='UPDATE' then c end);
  return new; end $$;
do $$ declare t text; begin foreach t in array array['offices','members','accounts','services','refunds','entries','invoices','settlements','hotels','employees','payroll'] loop
  execute format('drop trigger if exists audit_t on tktr.%I; create trigger audit_t after insert or update on tktr.%I for each row execute function tktr.audit_t()',t,t);
end loop; end $$;

-- ===== الصلاحيات: كل عملية وما تحتاجه =====
create table if not exists tktr.api(fn text primary key, perm text not null);
alter table tktr.api enable row level security;
insert into tktr.api values
 ('dashboard','read'),('accounts','read'),('services','read'),('service','read'),('entries','read'),('entry','read'),('statement','read'),('open_items','read'),
 ('settlements','read'),('invoices','read'),('invoice','read'),('refunds','read'),('refund','read'),('rates','read'),('airline_report','read'),
 ('profit','read'),('save_account','party'),('save_service','service'),('void_service','approve'),('save_refund','refund'),('refund_stage','refund'),
 ('save_entry','money'),('void_entry','approve'),('review_entry','approve'),('settle','money'),('unsettle','approve'),('save_invoice','invoice'),('void_invoice','approve'),
 ('save_rate','money'),('members','manage'),('set_member','manage'),('new_invite','manage'),('save_office','manage'),('audit','manage'),('backup','manage'),('new_office_code','owner'),('hotels','read'),('save_hotel','service'),('employees','hr'),('save_employee','hr'),('pay_salary','hr'),('void_salary','hr'),('import_accounts','manage'),('tjq','read')
on conflict(fn) do update set perm=excluded.perm;
create or replace function tktr.perms(r text) returns text[] language sql immutable set search_path=pg_catalog as $$
 select case r when 'admin' then array['read','party','service','refund','money','approve','invoice','hr','manage']
  when 'accountant' then array['read','party','service','refund','money','approve','invoice','hr']
  when 'cashier' then array['read','party','money','invoice']
  when 'refunds' then array['read','party','service','refund']
  when 'entry' then array['read','party','service','invoice']
  when 'viewer' then array['read'] else '{}'::text[] end $$;
create or replace function tktr.can(x text) returns boolean language sql stable security definer set search_path=tktr,pg_temp as
$$ select coalesce((select x=any(perms(m.role)) or (x='owner' and m.role='admin' and o.is_owner) from members m join offices o on o.id=m.office_id where m.user_id=auth.uid() and m.active),false) $$;

-- ===== المكتب والمستخدمون =====
create or replace function tktr.f_me(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select jsonb_build_object('user_id',m.user_id,'name',m.full_name,'role',m.role,'active',m.active,
  'perms',case when m.active then to_jsonb(perms(m.role)) else '[]' end,'owner',m.active and m.role='admin' and o.is_owner,
  'office',jsonb_build_object('name',o.name,'phone',o.phone,'address',o.address,'footer',o.footer,'lock_date',o.lock_date,'refund_days',o.refund_days))
 from members m join offices o on o.id=m.office_id where m.user_id=auth.uid() $$;
create or replace function tktr.take_code(c text,k text) returns tktr.codes language plpgsql security definer set search_path=tktr,pg_temp as $$
declare r codes; begin
  update codes set used_by=auth.uid(),used_at=now() where code=upper(regexp_replace(coalesce(norm(c),''),'[^A-Za-z0-9]','','g')) and kind=k and used_by is null and expires_at>now() returning * into r;
  return r; end $$;
create or replace function tktr.f_join(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare c codes; o uuid; nm text:=btrim(coalesce(p->>'full_name','')); k text:=case when p->>'mode'='office' then 'office' else 'invite' end; first boolean;
begin
  if exists(select 1 from members where user_id=auth.uid()) then raise exception 'حسابك مرتبط بمكتب مسبقًا'; end if;
  if length(nm) not between 2 and 80 then raise exception 'اكتب اسمك'; end if;
  if (select count(*) from attempts where user_id=auth.uid() and at>now()-interval '15 minutes')>=8 then return jsonb_build_object('error','محاولات كثيرة. انتظر ربع ساعة ثم جرّب'); end if;
  if k='office' and length(btrim(coalesce(p->>'office','')))<2 then raise exception 'اكتب اسم المكتب'; end if;
  c:=take_code(p->>'code',k);
  if c.code is null then insert into attempts values(auth.uid()); return jsonb_build_object('error','الكود غير صحيح أو مستعمل أو انتهت مدته'); end if;
  if k='office' then
    lock table offices in share row exclusive mode;
    first:=not exists(select 1 from offices);
    insert into offices(name,is_owner) values(btrim(p->>'office'),first) returning id into o;
    insert into members values(auth.uid(),o,nm,auth.jwt()->>'email','admin');
    insert into accounts(office_id,code,name,type,sys) values
     (o,1,'إيرادات المبيعات','system','sales'),(o,2,'تكلفة المشتريات','system','purchases'),(o,3,'مردودات المبيعات','system','sales_ret'),
     (o,4,'مردودات المشتريات','system','purch_ret'),(o,5,'أرصدة افتتاحية','system','opening'),(o,6,'خصم مسموح به','system','discount'),
     (o,10,'الخزينة الرئيسية','cash',null),(o,11,'المصرف','bank',null),(o,20,'مصاريف عمومية','expense',null),(o,21,'رواتب','expense',null),
     (o,100,'زبون نقدي','customer',null);
    insert into counters values(o,'account',100);
  else insert into members values(auth.uid(),c.office_id,nm,auth.jwt()->>'email',c.role); end if;
  return f_me('{}'); end $$;
create or replace function tktr.f_new_invite(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare c text:=rnd_code(); begin
  if coalesce(array_length(perms(p->>'role'),1),0)=0 then raise exception 'اختر الدور'; end if;
  insert into codes(code,kind,office_id,role,label,expires_at) values(c,'invite',oid(),p->>'role',left(p->>'label',80),now()+interval '7 days');
  return jsonb_build_object('code',c); end $$;
create or replace function tktr.f_new_office_code(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare c text:=rnd_code(); begin insert into codes(code,kind,label,expires_at) values(c,'office',left(p->>'label',80),now()+interval '14 days'); return jsonb_build_object('code',c); end $$;
create or replace function tktr.f_members(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select jsonb_build_object('rows',coalesce((select jsonb_agg(jsonb_build_object('user_id',user_id,'name',full_name,'email',email,'role',role,'active',active,'me',user_id=auth.uid()) order by created_at) from members where office_id=oid()),'[]'),
  'invites',coalesce((select jsonb_agg(jsonb_build_object('label',label,'role',role,'expires',expires_at)) from codes where office_id=oid() and used_by is null and expires_at>now()),'[]')) $$;
create or replace function tktr.f_set_member(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
begin
  if id(p,'user_id')=auth.uid() then raise exception 'لا يمكنك تغيير دورك أو إيقاف حسابك بنفسك'; end if;
  if coalesce(array_length(perms(p->>'role'),1),0)=0 then raise exception 'اختر الدور'; end if;
  update members set role=p->>'role',active=(p->>'active')::boolean where user_id=id(p,'user_id') and office_id=oid();
  if not found then raise exception 'المستخدم غير موجود'; end if; return '{}'; end $$;
create or replace function tktr.f_save_office(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
begin update offices set name=btrim(p->>'name'),phone=norm(p->>'phone'),address=left(p->>'address',200),footer=left(p->>'footer',300),lock_date=day(p,'lock_date'),refund_days=num(p,'refund_days')::int where id=oid(); return f_me('{}'); end $$;

-- ===== الحسابات =====
create or replace view tktr.moves as
 select e.id entry_id,e.office_id,e.no,e.date,e.kind,e.doc_no,e.statement,e.service_id,e.refund_id,e.debit_id account_id,e.credit_id other_id,e.debit_cur cur,e.debit amount,e.settle_d settle,e.created_at from tktr.entries e where not e.void
 union all
 select e.id,e.office_id,e.no,e.date,e.kind,e.doc_no,e.statement,e.service_id,e.refund_id,e.credit_id,e.debit_id,e.credit_cur,-e.credit,e.settle_c,e.created_at from tktr.entries e where not e.void;
create or replace function tktr.f_accounts(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 with b as(select account_id,cur,sum(amount) s from moves where office_id=oid() and (day(p,'to') is null or date<=day(p,'to')) group by 1,2)
 select jsonb_build_object('rows',coalesce(jsonb_agg(to_jsonb(a)-'office_id'-'op_id'||jsonb_build_object('bal',coalesce((select jsonb_object_agg(cur,s) from b where b.account_id=a.id and s<>0),'{}')) order by a.code desc),'[]'))
 from accounts a where a.office_id=oid() and (p->'types' is null or a.type in(select jsonb_array_elements_text(p->'types'))) $$;
create or replace function tktr.f_save_account(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare i uuid:=id(p,'id'); t text:=p->>'type'; nm text:=btrim(coalesce(p->>'name','')); begin
  if nm='' then raise exception 'اكتب الاسم'; end if;
  if i is null then
    if t is null or t not in('customer','supplier','cash','bank','expense') then raise exception 'نوع الحساب غير صحيح'; end if;
    if t not in('customer','supplier') and not can('approve') then raise exception 'إضافة الخزائن والمصارف والمصاريف من صلاحية المحاسبة'; end if;
    select a.id into i from accounts a where office_id=oid() and op_id=id(p,'op_id'); if found then return jsonb_build_object('id',i); end if;
    if exists(select 1 from accounts where office_id=oid() and type=t and lower(name)=lower(nm)) then raise exception 'يوجد حساب بنفس الاسم'; end if;
    insert into accounts(office_id,code,name,type,class,phone,email,address,note,op_id)
    values(oid(),next_no('account'),nm,t,p->>'class',norm(p->>'phone'),p->>'email',p->>'address',p->>'note',id(p,'op_id')) returning accounts.id into i;
  else
    if exists(select 1 from accounts a where a.id=i and a.type not in('customer','supplier')) and not can('approve') then raise exception 'تعديل هذا الحساب من صلاحية المحاسبة'; end if;
    update accounts a set name=nm,class=p->>'class',phone=norm(p->>'phone'),email=p->>'email',address=p->>'address',note=p->>'note',active=coalesce((p->>'active')::boolean,true) where a.id=i and office_id=oid() and type<>'system';
    if not found then raise exception 'الحساب غير موجود'; end if;
  end if; return jsonb_build_object('id',i); end $$;
create or replace function tktr.f_statement(p jsonb) returns jsonb language plpgsql stable security definer set search_path=tktr,pg_temp as $$
declare a uuid:=id(p,'account'); c text:=cur(p,'cur'); f date:=coalesce(day(p,'from'),date '2000-01-01'); t date:=coalesce(day(p,'to'),date '2100-01-01'); r jsonb; op numeric; begin
  if not exists(select 1 from accounts where id=a and office_id=oid()) then raise exception 'اختر الحساب'; end if;
  select coalesce(sum(amount),0) into op from moves where office_id=oid() and account_id=a and moves.cur=c and date<f;
  select coalesce(jsonb_agg(x order by x.date,x.no),'[]') into r from(
    select m.no,m.date,m.kind,m.doc_no,m.amount,m.settle is not null settled,m.entry_id,m.service_id,o.name other,
      coalesce(nullif(m.statement,''),concat_ws(' · ',s.pax,s.route,s.ref)) statement,s.status,
      op+sum(m.amount) over(order by m.date,m.no) bal
    from moves m join accounts o on o.id=m.other_id left join services s on s.id=m.service_id
    where m.office_id=oid() and m.account_id=a and m.cur=c and m.date between f and t) x;
  return jsonb_build_object('opening',op,'rows',r,'closing',op+coalesce((select sum((v->>'amount')::numeric) from jsonb_array_elements(r) v),0),
   'curs',coalesce((select jsonb_agg(distinct m.cur) from moves m where m.office_id=oid() and m.account_id=a),'[]')); end $$;

-- ===== الخدمات =====
create or replace function tktr.svc_json(s tktr.services) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select to_jsonb(s)-'office_id'-'op_id'||jsonb_build_object('supplier',(select name from accounts where id=s.supplier_id),'customer',(select name from accounts where id=s.customer_id),
  'invoice_no',(select no from invoices where id=s.invoice_id),'hotel',(select name from hotels where id=s.hotel_id),'refund',(select jsonb_build_object('id',r.id,'no',r.no,'stage',r.stage) from refunds r where (r.service_id=s.id or r.result_id=s.id) and r.stage not in('rejected','cancelled') order by r.no desc limit 1)) $$;
create or replace function tktr.f_services(p jsonb) returns jsonb language plpgsql stable security definer set search_path=tktr,pg_temp as $$
declare q text:=like_q(p); r jsonb; n bigint; sm jsonb; lim int:=least(greatest(num(p,'limit')::int,1),1000); begin
  with f as(select s.* from services s join accounts c on c.id=s.customer_id join accounts v on v.id=s.supplier_id where s.office_id=oid()
    and (p->>'status' is null or s.status=p->>'status') and (p->>'type' is null or s.type=p->>'type')
    and (day(p,'from') is null or s.date>=day(p,'from')) and (day(p,'to') is null or s.date<=day(p,'to'))
    and (id(p,'customer') is null or s.customer_id=id(p,'customer')) and (id(p,'supplier') is null or s.supplier_id=id(p,'supplier'))
    and (p->>'uninvoiced' is null or (s.invoice_id is null and s.status<>'void' and s.customer_cur=p->>'cur'))
    and (q='%%' or s.pax ilike q or s.ref ilike q or replace(s.doc_no,'-','') ilike replace(q,'-','') or s.no::text=norm(p->>'q') or c.name ilike q or v.name ilike q or s.route ilike q)),
  pg as(select * from f order by date desc,no desc limit lim offset greatest(num(p,'offset')::int,0))
  select coalesce((select jsonb_agg(svc_json(pg::services) order by pg.date desc,pg.no desc) from pg),'[]'),(select count(*) from f),
   (select jsonb_object_agg(cur,j) from(select cur,jsonb_build_object('customer',sum(c),'supplier',sum(v)) j from(
      select customer_cur cur,due_customer c,0 v from f where status<>'void' union all select supplier_cur,0,due_supplier from f where status<>'void') z group by cur) y) into r,n,sm;
  return jsonb_build_object('rows',r,'total',n,'sums',coalesce(sm,'{}')); end $$;
create or replace function tktr.f_service(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as
$$ select svc_json(s) from services s where s.id=id(p,'id') and s.office_id=oid() $$;
-- قيدا البيع والشراء لكل خدمة، ويُحدَّثان معها
create or replace function tktr.post_service(s tktr.services) returns void language plpgsql security definer set search_path=tktr,pg_temp as $$
declare st text:=nullif(s.description,''); begin
  if exists(select 1 from entries where service_id=s.id and (settle_c is not null or settle_d is not null)) then raise exception 'الخدمة داخلة في تسوية. ألغِ التسوية أولًا'; end if;
  if s.due_customer=0 then update entries set void=true,void_reason='قيمة صفر' where service_id=s.id and leg='sale';
  else insert into entries(office_id,no,date,kind,doc_no,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,service_id,leg,created_by)
    values(s.office_id,next_no('entry'),s.date,'service',s.doc_no,st,case when s.due_customer>0 then sys('sales') else s.customer_id end,case when s.due_customer>0 then s.customer_id else sys('sales_ret') end,
      abs(s.due_customer),s.customer_cur,abs(s.due_customer),s.customer_cur,s.id,'sale',auth.uid())
    on conflict(service_id,leg) do update set date=excluded.date,doc_no=excluded.doc_no,statement=excluded.statement,credit_id=excluded.credit_id,debit_id=excluded.debit_id,credit=excluded.credit,credit_cur=excluded.credit_cur,debit=excluded.debit,debit_cur=excluded.debit_cur,void=false,void_reason=null,reviewed=false;
  end if;
  if s.due_supplier=0 then update entries set void=true,void_reason='قيمة صفر' where service_id=s.id and leg='purchase';
  else insert into entries(office_id,no,date,kind,doc_no,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,service_id,leg,created_by)
    values(s.office_id,next_no('entry'),s.date,'service',s.doc_no,st,case when s.due_supplier>0 then s.supplier_id else sys('purch_ret') end,case when s.due_supplier>0 then sys('purchases') else s.supplier_id end,
      abs(s.due_supplier),s.supplier_cur,abs(s.due_supplier),s.supplier_cur,s.id,'purchase',auth.uid())
    on conflict(service_id,leg) do update set date=excluded.date,doc_no=excluded.doc_no,statement=excluded.statement,credit_id=excluded.credit_id,debit_id=excluded.debit_id,credit=excluded.credit,credit_cur=excluded.credit_cur,debit=excluded.debit,debit_cur=excluded.debit_cur,void=false,void_reason=null,reviewed=false;
  end if; end $$;
create or replace function tktr.f_save_service(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare i uuid:=id(p,'id'); s services; o services; tx jsonb; t numeric; doc text; begin
  if i is null then select * into s from services where office_id=oid() and op_id=id(p,'op_id'); if found then return svc_json(s); end if;
  else select * into o from services where services.id=i and office_id=oid() for update;
    if not found then raise exception 'الخدمة غير موجودة'; end if;
    if o.status in('refund','void') then raise exception 'الترجيع أو الملغى لا يُعدَّل من هنا'; end if;
    if o.invoice_id is not null then raise exception 'الخدمة داخل فاتورة. ألغِ الفاتورة أولًا'; end if;
    if exists(select 1 from refunds r where r.service_id=i and r.stage not in('rejected','cancelled')) then raise exception 'على هذه الخدمة ترجيع قائم، فلا يمكن تعديلها'; end if;
    perform chk_date(o.date);
  end if;
  if coalesce(p->>'status','') not in('new','change') then raise exception 'الحالة غير صحيحة. الترجيع يُفتح من قسم الترجيعات'; end if;
  if btrim(coalesce(p->>'pax',''))='' then raise exception 'اكتب اسم المسافر أو المعني'; end if;
  s.office_id:=oid(); s.date:=chk_date(day(p,'date')); s.status:=p->>'status'; s.type:=p->>'type';
  if s.type is null or s.type not in('ticket','insurance','hotel','visa','car','misc') then raise exception 'اختر نوع الخدمة'; end if;
  s.supplier_id:=acc(id(p,'supplier_id'),'{supplier}'); s.customer_id:=acc(id(p,'customer_id'),'{customer}');
  doc:=norm(p->>'doc_no');
  if s.type='ticket' and regexp_replace(coalesce(doc,''),'\D','','g')~'^\d{13}$' then doc:=regexp_replace(regexp_replace(doc,'\D','','g'),'^(\d{3})','\1-'); end if;
  if s.type='ticket' and s.status='new' and doc is not null and exists(select 1 from services x where x.office_id=oid() and x.doc_no=doc and x.type='ticket' and x.status='new' and x.id is distinct from i) then raise exception 'رقم التذكرة % مسجّل مسبقًا',doc; end if;
  s.doc_no:=doc; s.ref:=upper(norm(p->>'ref')); s.pax:=left(btrim(p->>'pax'),120); s.description:=left(p->>'description',300); s.route:=upper(left(p->>'route',120));
  s.scope:=p->>'scope'; s.cabin:=p->>'cabin'; s.pax_type:=p->>'pax_type'; s.gender:=p->>'gender'; s.note:=left(p->>'note',500);
  if s.type='hotel' then
    s.hotel_id:=id(p,'hotel_id'); s.check_in:=day(p,'check_in'); s.check_out:=day(p,'check_out'); s.rooms:=nullif(num(p,'rooms')::int,0);
    if s.hotel_id is not null and not exists(select 1 from hotels where hotels.id=s.hotel_id and office_id=oid()) then raise exception 'اختر فندقًا من القائمة'; end if;
    if s.check_out<=s.check_in then raise exception 'تاريخ المغادرة يجب أن يكون بعد الدخول'; end if;
  end if;
  s.supplier_cur:=cur(p,'supplier_cur'); s.customer_cur:=cur(p,'customer_cur');
  s.rate:=case when s.supplier_cur=s.customer_cur then 1 else num(p,'rate') end; if s.rate<=0 then raise exception 'اكتب سعر الصرف'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('code',upper(left(norm(v->>'code'),4)),'amount',round(num(v,'amount'),3))),'[]'),coalesce(sum(round(num(v,'amount'),3)),0) into tx,t
   from jsonb_array_elements(case when jsonb_typeof(p->'taxes')='array' then p->'taxes' else '[]' end) v where norm(v->>'code') is not null and num(v,'amount')<>0;
  s.taxes:=tx; s.tax:=t; s.base:=round(num(p,'base'),3); s.comm:=round(num(p,'comm'),3); s.extra:=round(num(p,'extra'),3); s.penalty:=round(num(p,'penalty'),3);
  s.cust_extra:=round(num(p,'cust_extra'),3); s.cust_discount:=round(num(p,'cust_discount'),3);
  if least(s.base,s.comm,s.extra,s.penalty,s.cust_extra,s.cust_discount)<0 then raise exception 'المبالغ لا تكون سالبة'; end if;
  s.due_supplier:=s.base+s.tax-s.comm+s.extra+s.penalty; s.due_customer:=round(s.due_supplier*s.rate,3)+s.cust_extra-s.cust_discount;
  if s.due_supplier<0 or s.due_customer<0 then raise exception 'المستحق أصبح سالبًا. راجع العمولة والتخفيض'; end if;
  if i is null then
    insert into services(office_id,no,date,status,type,supplier_id,customer_id,doc_no,ref,pax,description,route,scope,cabin,pax_type,gender,supplier_cur,customer_cur,rate,base,taxes,tax,comm,extra,penalty,cust_extra,cust_discount,due_supplier,due_customer,note,hotel_id,check_in,check_out,rooms,op_id,created_by)
    values(s.office_id,next_no('service'),s.date,s.status,s.type,s.supplier_id,s.customer_id,s.doc_no,s.ref,s.pax,s.description,s.route,s.scope,s.cabin,s.pax_type,s.gender,s.supplier_cur,s.customer_cur,s.rate,s.base,s.taxes,s.tax,s.comm,s.extra,s.penalty,s.cust_extra,s.cust_discount,s.due_supplier,s.due_customer,s.note,s.hotel_id,s.check_in,s.check_out,s.rooms,id(p,'op_id'),auth.uid()) returning * into s;
  else
    update services x set date=s.date,status=s.status,type=s.type,supplier_id=s.supplier_id,customer_id=s.customer_id,doc_no=s.doc_no,ref=s.ref,pax=s.pax,description=s.description,route=s.route,scope=s.scope,cabin=s.cabin,pax_type=s.pax_type,gender=s.gender,supplier_cur=s.supplier_cur,customer_cur=s.customer_cur,rate=s.rate,base=s.base,taxes=s.taxes,tax=s.tax,comm=s.comm,extra=s.extra,penalty=s.penalty,cust_extra=s.cust_extra,cust_discount=s.cust_discount,due_supplier=s.due_supplier,due_customer=s.due_customer,note=s.note,hotel_id=s.hotel_id,check_in=s.check_in,check_out=s.check_out,rooms=s.rooms where x.id=i returning * into s;
  end if;
  perform post_service(s); return svc_json(s); end $$;
create or replace function tktr.do_void_service(i uuid,why text) returns void language plpgsql security definer set search_path=tktr,pg_temp as $$
declare s services; begin
  select * into s from services where services.id=i and office_id=oid() for update; if not found then raise exception 'الخدمة غير موجودة'; end if;
  if s.status='void' then raise exception 'الخدمة ملغاة مسبقًا'; end if;
  perform chk_date(s.date);
  if s.invoice_id is not null then raise exception 'الخدمة داخل فاتورة. ألغِ الفاتورة أولًا'; end if;
  if exists(select 1 from entries where service_id=i and (settle_c is not null or settle_d is not null)) then raise exception 'الخدمة داخلة في تسوية. ألغِ التسوية أولًا'; end if;
  update entries set void=true,void_reason=why where service_id=i; update services set status='void',note=concat_ws(' | ',nullif(note,''),'سبب الإلغاء: '||why) where services.id=i; end $$;
create or replace function tktr.f_void_service(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare i uuid:=id(p,'id'); w text:=btrim(coalesce(p->>'reason','')); begin
  if w='' then raise exception 'اكتب سبب الإلغاء'; end if;
  if exists(select 1 from services where services.id=i and status='refund') then raise exception 'ألغِ الترجيع من قسم الترجيعات'; end if;
  if exists(select 1 from refunds r where r.service_id=i and r.stage not in('rejected','cancelled')) then raise exception 'على هذه الخدمة ترجيع قائم'; end if;
  perform do_void_service(i,left(w,200)); return '{}'; end $$;

-- ===== الترجيعات =====
create or replace function tktr.ref_json(r tktr.refunds) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select to_jsonb(r)-'office_id'-'op_id'||jsonb_build_object('service',svc_json(s),'days',coalesce(r.closed_at::date,current_date)-r.date) from services s where s.id=r.service_id $$;
create or replace function tktr.f_refunds(p jsonb) returns jsonb language plpgsql stable security definer set search_path=tktr,pg_temp as $$
declare q text:=like_q(p); r jsonb; n bigint; c jsonb; lim int:=least(greatest(num(p,'limit')::int,1),1000); begin
  with f as(select r.* from refunds r join services s on s.id=r.service_id join accounts cu on cu.id=s.customer_id join accounts v on v.id=s.supplier_id where r.office_id=oid()
    and (day(p,'from') is null or r.date>=day(p,'from')) and (day(p,'to') is null or r.date<=day(p,'to'))
    and (id(p,'supplier') is null or s.supplier_id=id(p,'supplier'))
    and (q='%%' or s.pax ilike q or s.ref ilike q or replace(s.doc_no,'-','') ilike replace(q,'-','') or r.no::text=norm(p->>'q') or cu.name ilike q or v.name ilike q)),
  g as(select * from f where (p->>'stage' is null or stage=p->>'stage') and (p->>'open' is null or stage not in('paid','rejected','cancelled'))),
  pg as(select * from g order by no desc limit lim offset greatest(num(p,'offset')::int,0))
  select coalesce((select jsonb_agg(ref_json(pg::refunds) order by pg.no desc) from pg),'[]'),(select count(*) from g),(select jsonb_object_agg(stage,k) from(select stage,count(*) k from f group by 1) z) into r,n,c;
  return jsonb_build_object('rows',r,'total',n,'counts',coalesce(c,'{}')); end $$;
create or replace function tktr.f_refund(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select ref_json(r)||jsonb_build_object('events',(select jsonb_agg(jsonb_build_object('stage',stage,'note',note,'by',by_name,'at',at) order by id) from refund_events where refund_id=r.id)) from refunds r where r.id=id(p,'id') and r.office_id=oid() $$;
create or replace function tktr.f_save_refund(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare i uuid:=id(p,'id'); r refunds; s services; prev numeric; prevc numeric; g numeric; sr numeric; cr numeric; d date; k text:=p->>'kind'; begin
  if i is null then select * into r from refunds where office_id=oid() and op_id=id(p,'op_id'); if found then return f_refund(jsonb_build_object('id',r.id)); end if;
  else select * into r from refunds where refunds.id=i and office_id=oid() for update; if not found then raise exception 'الترجيع غير موجود'; end if;
    if r.stage not in('requested','submitted') then raise exception 'لا تُعدَّل المبالغ بعد الاعتماد. ألغِ الاعتماد أولًا'; end if; end if;
  select * into s from services where services.id=coalesce(r.service_id,id(p,'service_id')) and office_id=oid() for update;
  if not found or s.status not in('new','change') then raise exception 'اختر تذكرة صادرة قابلة للترجيع'; end if;
  if k is null or k not in('full','partial','tax') then raise exception 'اختر نوع الترجيع'; end if;
  d:=chk_date(day(p,'date')); if d<s.date then raise exception 'تاريخ الترجيع قبل تاريخ إصدار التذكرة'; end if;
  select coalesce(sum(gross),0),coalesce(sum(customer_refund),0) into prev,prevc from refunds x where x.service_id=s.id and x.id is distinct from i and x.stage not in('rejected','cancelled');
  if k='full' and prev>0 then raise exception 'على هذه التذكرة ترجيع سابق قائم'; end if;
  g:=case k when 'full' then s.due_supplier else round(num(p,'gross'),3) end;
  if g<=0 then raise exception 'اكتب المبلغ المطلوب ترجيعه'; end if;
  if g+prev>s.due_supplier then raise exception 'المبلغ أكبر من المتبقي على التذكرة (%)',s.due_supplier-prev; end if;
  if least(num(p,'used'),num(p,'penalty'),num(p,'noshow'),num(p,'nonref'),num(p,'fee'))<0 then raise exception 'الخصومات لا تكون سالبة'; end if;
  sr:=g-round(num(p,'used'),3)-round(num(p,'penalty'),3)-round(num(p,'noshow'),3)-round(num(p,'nonref'),3);
  if sr<0 then raise exception 'الخصومات أكبر من قيمة التذكرة'; end if;
  cr:=round(sr*s.rate,3)-round(num(p,'fee'),3); if cr<0 then raise exception 'رسوم المكتب أكبر من مستحق العميل'; end if;
  if cr+prevc>s.due_customer then raise exception 'مستحق العميل أكبر مما دفعه (%)',s.due_customer; end if;
  if i is null then
    insert into refunds(office_id,no,service_id,kind,date,reason,gross,used,penalty,noshow,nonref,fee,supplier_refund,customer_refund,note,op_id,created_by)
    values(oid(),next_no('refund'),s.id,k,d,left(p->>'reason',200),g,num(p,'used'),num(p,'penalty'),num(p,'noshow'),num(p,'nonref'),num(p,'fee'),sr,cr,left(p->>'note',500),id(p,'op_id'),auth.uid()) returning refunds.id into i;
    insert into refund_events(office_id,refund_id,stage,by_name) values(oid(),i,'requested',who());
  else update refunds x set kind=k,date=d,reason=left(p->>'reason',200),gross=g,used=num(p,'used'),penalty=num(p,'penalty'),noshow=num(p,'noshow'),nonref=num(p,'nonref'),fee=num(p,'fee'),supplier_refund=sr,customer_refund=cr,note=left(p->>'note',500) where x.id=i; end if;
  return f_refund(jsonb_build_object('id',i)); end $$;
create or replace function tktr.f_refund_stage(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare r refunds; s services; n services; t text:=p->>'stage'; d date; ca uuid:=id(p,'cash'); w text:=left(btrim(coalesce(p->>'note','')),200); begin
  select * into r from refunds where refunds.id=id(p,'id') and office_id=oid() for update; if not found then raise exception 'الترجيع غير موجود'; end if;
  if r.stage=t then return f_refund(jsonb_build_object('id',r.id)); end if;
  if not coalesce(case r.stage when 'requested' then t in('submitted','approved','rejected','cancelled') when 'submitted' then t in('approved','rejected','cancelled')
    when 'approved' then t in('received','paid','cancelled') when 'received' then t in('paid','cancelled') else false end,false) then raise exception 'لا يمكن الانتقال إلى هذه المرحلة'; end if;
  if t in('rejected','cancelled') and w='' then raise exception 'اكتب السبب'; end if;
  select * into s from services where services.id=r.service_id;
  d:=case when t in('approved','received','paid') then chk_date(coalesce(day(p,'date'),current_date)) end;
  if t='approved' then
    if not can('approve') and not can('refund') then raise exception 'لا تملك صلاحية الاعتماد'; end if;
    -- الترجيع الكامل يعكس بنود التذكرة نفسها، والجزئي يُسجَّل كأساسي أو كضرائب
    insert into services(office_id,no,date,status,type,supplier_id,customer_id,doc_no,ref,pax,description,route,scope,cabin,pax_type,gender,supplier_cur,customer_cur,rate,base,taxes,tax,comm,extra,penalty,cust_discount,due_supplier,due_customer,original_id,created_by)
    values(oid(),next_no('service'),d,'refund',s.type,s.supplier_id,s.customer_id,s.doc_no,s.ref,s.pax,'ترجيع '||coalesce(s.doc_no,'خدمة رقم '||s.no)||' · '||s.pax,s.route,s.scope,s.cabin,s.pax_type,s.gender,s.supplier_cur,s.customer_cur,s.rate,
      case r.kind when 'full' then -s.base when 'partial' then -r.gross else 0 end,
      case r.kind when 'full' then coalesce((select jsonb_agg(jsonb_build_object('code',v->>'code','amount',-(v->>'amount')::numeric)) from jsonb_array_elements(s.taxes) v),'[]') when 'tax' then jsonb_build_array(jsonb_build_object('code','TAX','amount',-r.gross)) else '[]' end,
      case r.kind when 'full' then -s.tax when 'tax' then -r.gross else 0 end,case r.kind when 'full' then -s.comm else 0 end,case r.kind when 'full' then -s.extra else 0 end,
      r.gross-r.supplier_refund+case r.kind when 'full' then -s.penalty else 0 end,-r.fee,-r.supplier_refund,-r.customer_refund,s.id,auth.uid()) returning * into n;
    perform post_service(n); update refunds set result_id=n.id where refunds.id=r.id;
  elsif t='received' and ca is not null and r.supplier_refund>0 then
    insert into entries(office_id,no,date,kind,doc_no,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,refund_id,created_by)
    values(oid(),next_no('entry'),d,'receipt','RF-'||r.no,'استلام ترجيع '||coalesce(s.doc_no,'')||' · '||s.pax,s.supplier_id,acc(ca,'{cash,bank}'),r.supplier_refund,s.supplier_cur,r.supplier_refund,s.supplier_cur,r.id,auth.uid());
  elsif t='paid' and ca is not null and r.customer_refund>0 then
    insert into entries(office_id,no,date,kind,doc_no,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,refund_id,created_by)
    values(oid(),next_no('entry'),d,'payment','RF-'||r.no,'تسليم ترجيع '||coalesce(s.doc_no,'')||' · '||s.pax,acc(ca,'{cash,bank}'),s.customer_id,r.customer_refund,s.customer_cur,r.customer_refund,s.customer_cur,r.id,auth.uid());
  elsif t='cancelled' and r.result_id is not null then
    if not can('approve') then raise exception 'إلغاء ترجيع معتمد من صلاحية المحاسبة'; end if;
    if exists(select 1 from entries where refund_id=r.id and not void) then raise exception 'ألغِ سند الاستلام المرتبط بالترجيع أولًا'; end if;
    perform do_void_service(r.result_id,w);
  end if;
  if ca is not null and t in('received','paid') and not can('money') then raise exception 'حركة الخزينة من صلاحية المحاسبة أو الخزينة. اختر «بدون حركة خزينة»'; end if;
  update refunds set stage=t,closed_at=case when t in('paid','rejected','cancelled') then now() end where refunds.id=r.id;
  insert into refund_events(office_id,refund_id,stage,note,by_name) values(oid(),r.id,t,nullif(concat_ws(' · ',nullif(w,''),case when t in('received','paid') and ca is null then 'بدون حركة خزينة' end),''),who());
  return f_refund(jsonb_build_object('id',r.id)); end $$;

-- ===== القيود والسندات =====
create or replace function tktr.ent_json(e tktr.entries) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select to_jsonb(e)-'office_id'-'op_id'||jsonb_build_object('credit_name',(select name from accounts where id=e.credit_id),'debit_name',(select name from accounts where id=e.debit_id),'by',(select full_name from members where user_id=e.created_by),'svc',(select pax from services where id=e.service_id)) $$;
create or replace function tktr.f_entries(p jsonb) returns jsonb language plpgsql stable security definer set search_path=tktr,pg_temp as $$
declare q text:=like_q(p); r jsonb; n bigint; lim int:=least(greatest(num(p,'limit')::int,1),1000); begin
  with f as(select e.* from entries e join accounts c on c.id=e.credit_id join accounts d on d.id=e.debit_id where e.office_id=oid()
    and (p->>'kind' is null or e.kind=p->>'kind') and (p->>'unreviewed' is null or (not e.reviewed and not e.void)) and (p->>'novoid' is null or not e.void)
    and (day(p,'from') is null or e.date>=day(p,'from')) and (day(p,'to') is null or e.date<=day(p,'to')) and (id(p,'account') is null or id(p,'account') in(e.credit_id,e.debit_id))
    and (q='%%' or e.statement ilike q or replace(e.doc_no,'-','') ilike replace(q,'-','') or e.person ilike q or e.no::text=norm(p->>'q') or c.name ilike q or d.name ilike q)),
  pg as(select * from f order by date desc,no desc limit lim offset greatest(num(p,'offset')::int,0))
  select coalesce((select jsonb_agg(ent_json(pg::entries) order by pg.date desc,pg.no desc) from pg),'[]'),(select count(*) from f) into r,n;
  return jsonb_build_object('rows',r,'total',n); end $$;
create or replace function tktr.f_entry(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as
$$ select ent_json(e) from entries e where e.id=id(p,'id') and e.office_id=oid() $$;
create or replace function tktr.f_save_entry(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare e entries; k text:=p->>'kind'; c uuid; d uuid; ca numeric; da numeric; cc text:=cur(p,'credit_cur'); dc text:=cur(p,'debit_cur'); begin
  select * into e from entries where office_id=oid() and op_id=id(p,'op_id'); if found then return ent_json(e); end if;
  if k is null or k not in('journal','receipt','payment','expense','deposit','withdraw','opening') then raise exception 'نوع القيد غير صحيح'; end if;
  if k in('journal','opening') and not can('approve') then raise exception 'القيود اليدوية والافتتاحية من صلاحية المحاسبة'; end if;
  c:=id(p,'credit_id'); d:=id(p,'debit_id');
  if k='receipt' then perform acc(d,'{cash,bank}'),acc(c,'{customer,supplier}'); elsif k='payment' then perform acc(c,'{cash,bank}'),acc(d,'{customer,supplier}');
  elsif k='expense' then perform acc(c,'{cash,bank}'),acc(d,'{expense}'); elsif k='deposit' then perform acc(c,'{cash}'),acc(d,'{bank}'); elsif k='withdraw' then perform acc(c,'{bank}'),acc(d,'{cash}');
  elsif k='opening' then c:=coalesce(c,sys('opening')); d:=coalesce(d,sys('opening')); perform acc(c,'{customer,supplier,cash,bank,system}'),acc(d,'{customer,supplier,cash,bank,system}');
    if sys('opening') not in(c,d) then raise exception 'الرصيد الافتتاحي يكون مقابل حساب واحد'; end if;
  else perform acc(c,'{customer,supplier,cash,bank,expense,system}'),acc(d,'{customer,supplier,cash,bank,expense,system}'); end if;
  if c=d then raise exception 'الحساب الدائن والمدين نفس الحساب'; end if;
  ca:=round(num(p,'credit'),3); da:=case when cc=dc then ca else round(num(p,'debit'),3) end; if ca<=0 or da<=0 then raise exception 'اكتب المبلغ'; end if;
  if coalesce(p->>'method','') not in('','cash','cheque','transfer','card') then raise exception 'طريقة الدفع غير صحيحة'; end if;
  if p->>'method'='cheque' and coalesce(norm(p->>'doc_no'),'')='' then raise exception 'اكتب رقم الصك'; end if;
  insert into entries(office_id,no,date,kind,doc_no,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,op_id,created_by,method,person)
  values(oid(),next_no('entry'),chk_date(day(p,'date')),k,left(norm(p->>'doc_no'),60),left(p->>'statement',300),c,d,ca,cc,da,dc,id(p,'op_id'),auth.uid(),nullif(p->>'method',''),nullif(left(trim(p->>'person'),120),'')) returning * into e;
  return ent_json(e); end $$;
create or replace function tktr.f_void_entry(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare e entries; w text:=btrim(coalesce(p->>'reason','')); r refunds; begin
  select * into e from entries where entries.id=id(p,'id') and office_id=oid() for update; if not found then raise exception 'القيد غير موجود'; end if;
  if w='' then raise exception 'اكتب سبب الإلغاء'; end if; if e.void then raise exception 'القيد ملغى مسبقًا'; end if; perform chk_date(e.date);
  if e.service_id is not null then raise exception 'هذا قيد خدمة. ألغِ الخدمة نفسها'; end if; if e.invoice_id is not null then raise exception 'هذا قيد فاتورة. ألغِ الفاتورة نفسها'; end if; if e.payroll_id is not null then raise exception 'هذا قيد راتب. ألغِه من صفحة الموظفين'; end if;
  if e.settle_c is not null or e.settle_d is not null then raise exception 'القيد داخل تسوية. ألغِ التسوية أولًا'; end if;
  update entries set void=true,void_reason=left(w,200) where entries.id=e.id;
  if e.refund_id is not null then
    select * into r from refunds where refunds.id=e.refund_id for update;
    if e.kind='receipt' and r.stage='paid' then raise exception 'ألغِ سند التسليم للعميل أولًا'; end if;
    update refunds set stage=case when e.kind='payment' and exists(select 1 from refund_events v where v.refund_id=r.id and v.stage='received') then 'received' else 'approved' end,closed_at=null where refunds.id=r.id;
    insert into refund_events(office_id,refund_id,stage,note,by_name) select oid(),x.id,x.stage,'رجوع بعد إلغاء السند '||e.no||': '||w,who() from refunds x where x.id=r.id;
  end if; return '{}'; end $$;
create or replace function tktr.f_review_entry(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as
$$ begin update entries set reviewed=(p->>'reviewed')::boolean where entries.id=id(p,'id') and office_id=oid() and not void; if not found then raise exception 'القيد غير موجود'; end if; return '{}'; end $$;

-- ===== التسويات =====
create or replace function tktr.f_open_items(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select jsonb_build_object('rows',coalesce(jsonb_agg(jsonb_build_object('entry_id',m.entry_id,'no',m.no,'date',m.date,'kind',m.kind,'doc_no',m.doc_no,'amount',m.amount,'statement',coalesce(nullif(m.statement,''),s.pax)) order by m.date,m.no),'[]'))
 from moves m left join services s on s.id=m.service_id where m.office_id=oid() and m.account_id=id(p,'account') and m.cur=cur(p,'cur') and m.settle is null $$;
create or replace function tktr.f_settle(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare a uuid:=acc(id(p,'account'),'{customer,supplier}'); c text:=cur(p,'cur'); ids uuid[]; b numeric; pos numeric; k int; s uuid; begin
  select id into s from settlements where office_id=oid() and op_id=id(p,'op_id'); if found then return jsonb_build_object('id',s); end if;
  select array_agg(distinct v::uuid) into ids from jsonb_array_elements_text(p->'entries') v;
  perform 1 from entries where entries.id=any(ids) and office_id=oid() for update;
  select coalesce(sum(amount),0),coalesce(sum(amount) filter(where amount>0),0),count(*) into b,pos,k from moves m where m.office_id=oid() and m.account_id=a and m.cur=c and m.settle is null and m.entry_id=any(ids);
  if k<2 or k<>array_length(ids,1) then raise exception 'اختر حركتين مفتوحتين على الأقل'; end if; if b<>0 then raise exception 'المجموع يجب أن يكون صفرًا. الفرق الحالي %',b; end if;
  insert into settlements(office_id,no,date,account_id,cur,amount,note,op_id,created_by) values(oid(),next_no('settlement'),current_date,a,c,pos,left(p->>'note',200),id(p,'op_id'),auth.uid()) returning settlements.id into s;
  update entries set settle_d=case when debit_id=a and debit_cur=c then s else settle_d end,settle_c=case when credit_id=a and credit_cur=c then s else settle_c end where entries.id=any(ids) and office_id=oid();
  return jsonb_build_object('id',s); end $$;
create or replace function tktr.f_unsettle(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare s uuid:=id(p,'id'); begin if not exists(select 1 from settlements where settlements.id=s and office_id=oid()) then raise exception 'التسوية غير موجودة'; end if;
  update entries set settle_c=nullif(settle_c,s),settle_d=nullif(settle_d,s) where office_id=oid() and s in(settle_c,settle_d);
  update settlements set amount=0,note='ملغاة'||coalesce(' | '||nullif(note,''),'') where settlements.id=s; return '{}'; end $$;
create or replace function tktr.f_settlements(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 with f as(select s.*,a.name account from settlements s join accounts a on a.id=s.account_id where s.office_id=oid() and a.name ilike like_q(p)),
 pg as(select * from f order by no desc limit least(greatest(num(p,'limit')::int,1),1000) offset greatest(num(p,'offset')::int,0))
 select jsonb_build_object('total',(select count(*) from f),'rows',coalesce((select jsonb_agg(to_jsonb(pg)-'office_id'-'op_id' order by no desc) from pg),'[]')) $$;

-- ===== الفواتير =====
create or replace function tktr.f_invoices(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 with f as(select i.*,a.name customer,(select count(*) from services s where s.invoice_id=i.id) items from invoices i join accounts a on a.id=i.customer_id where i.office_id=oid() and (a.name ilike like_q(p) or i.to_name ilike like_q(p) or i.no::text=norm(p->>'q'))),
 pg as(select * from f order by no desc limit least(greatest(num(p,'limit')::int,1),1000) offset greatest(num(p,'offset')::int,0))
 select jsonb_build_object('total',(select count(*) from f),'rows',coalesce((select jsonb_agg(to_jsonb(pg)-'office_id'-'op_id' order by no desc) from pg),'[]')) $$;
create or replace function tktr.f_invoice(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select to_jsonb(i)-'office_id'-'op_id'||jsonb_build_object('customer',a.name,'items',coalesce((select jsonb_agg(svc_json(s) order by s.no) from services s where s.invoice_id=i.id),'[]')) from invoices i join accounts a on a.id=i.customer_id where i.id=id(p,'id') and i.office_id=oid() $$;
create or replace function tktr.f_save_invoice(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare i uuid; c uuid; cc text:=cur(p,'cur'); ids uuid[]; t numeric; k int; ds numeric:=round(num(p,'discount'),3); d date; n int; begin
  select id into i from invoices where office_id=oid() and op_id=id(p,'op_id'); if found then return jsonb_build_object('id',i); end if;
  c:=acc(id(p,'customer_id'),'{customer}'); d:=chk_date(day(p,'date')); select array_agg(distinct v::uuid) into ids from jsonb_array_elements_text(p->'services') v;
  perform 1 from services where services.id=any(ids) and office_id=oid() for update;
  select sum(due_customer),count(*) into t,k from services s where s.id=any(ids) and s.office_id=oid() and s.customer_id=c and s.customer_cur=cc and s.invoice_id is null and s.status<>'void';
  if k=0 or k is distinct from array_length(ids,1) then raise exception 'اختر خدمات غير مفوترة لنفس العميل والعملة'; end if;
  if ds<0 or ds>greatest(t,0) then raise exception 'التخفيض أكبر من الإجمالي'; end if;
  if ds>0 and not can('money') then raise exception 'التخفيض من صلاحية المحاسبة أو الخزينة'; end if;
  insert into invoices(office_id,no,date,customer_id,to_name,cur,subtotal,discount,total,note,op_id,created_by) values(oid(),next_no('invoice'),d,c,left(p->>'to_name',160),cc,t,ds,t-ds,left(p->>'note',400),id(p,'op_id'),auth.uid()) returning invoices.id,no into i,n;
  update services set invoice_id=i where services.id=any(ids) and office_id=oid();
  if ds>0 then insert into entries(office_id,no,date,kind,doc_no,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,invoice_id,created_by) values(oid(),next_no('entry'),d,'discount','INV-'||n,'تخفيض الفاتورة '||n,c,sys('discount'),ds,cc,ds,cc,i,auth.uid()); end if;
  return jsonb_build_object('id',i); end $$;
create or replace function tktr.f_void_invoice(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare i invoices; begin select * into i from invoices where invoices.id=id(p,'id') and office_id=oid() for update; if not found or i.void then raise exception 'الفاتورة غير موجودة أو ملغاة'; end if; perform chk_date(i.date);
  if btrim(coalesce(p->>'reason',''))='' then raise exception 'اكتب سبب الإلغاء'; end if;
  if exists(select 1 from entries where invoice_id=i.id and settle_c is not null) then raise exception 'تخفيض الفاتورة داخل تسوية. ألغِ التسوية أولًا'; end if;
  update entries set void=true,void_reason=p->>'reason' where invoice_id=i.id; update services set invoice_id=null where invoice_id=i.id;
  update invoices set void=true,note=concat_ws(' | ',nullif(note,''),'سبب الإلغاء: '||left(p->>'reason',200)) where invoices.id=i.id; return '{}'; end $$;

-- ===== أسعار الصرف والتقارير =====
create or replace function tktr.f_rates(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select jsonb_build_object('now',coalesce((select jsonb_object_agg(cur,rate) from(select distinct on(cur) cur,rate from rates where office_id=oid() order by cur,id desc) x),'{}'),
 'rows',coalesce((select jsonb_agg(to_jsonb(y)-'office_id' order by id desc) from(select * from rates where office_id=oid() order by id desc limit 50) y),'[]')) $$;
create or replace function tktr.f_save_rate(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as
$$ begin if cur(p,'cur')='LYD' then raise exception 'الدينار هو العملة الأساسية'; end if; if num(p,'rate')<=0 then raise exception 'اكتب السعر'; end if; insert into rates(office_id,cur,rate,by_name) values(oid(),cur(p,'cur'),num(p,'rate'),who()); return '{}'; end $$;
create or replace function tktr.f_dashboard(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 with s as(select * from services where office_id=oid() and date between day(p,'from') and day(p,'to')),
 r as(select r.*,v.supplier_cur,v.customer_cur,v.pax,v.doc_no,a.name supplier,current_date-r.date days from refunds r join services v on v.id=r.service_id join accounts a on a.id=v.supplier_id where r.office_id=oid() and r.stage not in('paid','rejected','cancelled'))
 select jsonb_build_object(
  'status',coalesce((select jsonb_object_agg(status,k) from(select status,count(*) k from s group by 1) x),'{}'),
  'money',coalesce((select jsonb_object_agg(cur,j) from(select cur,jsonb_build_object('sales',sum(a),'cost',sum(b),'refunds',sum(c)) j from(select customer_cur cur,due_customer a,0::numeric b,case when status='refund' then -due_customer else 0 end c from s where status<>'void' union all select supplier_cur,0,due_supplier,0 from s where status<>'void') z group by cur) y),'{}'),
  'months',coalesce((select jsonb_agg(m order by m.month) from(select to_char(date,'YYYY-MM') "month",count(*) filter(where status in('new','change')) sold,count(*) filter(where status='refund') refunded from s where status<>'void' group by 1) m),'[]'),
  'stages',coalesce((select jsonb_object_agg(stage,k) from(select stage,count(*) k from r group by 1) x),'{}'),
  'owed',coalesce((select jsonb_object_agg(customer_cur,k) from(select customer_cur,sum(customer_refund) k from r where stage in('approved','received') group by 1) x),'{}'),
  'late',coalesce((select jsonb_agg(jsonb_build_object('id',id,'no',no,'pax',pax,'doc_no',doc_no,'supplier',supplier,'stage',stage,'days',days) order by days desc) from(select * from r where days>=(select refund_days from offices where id=oid()) order by days desc limit 8) x),'[]'),
  'late_n',(select count(*) from r where days>=(select refund_days from offices where id=oid())),
  'cash',coalesce((select jsonb_agg(x) from(select a.name,m.cur,sum(m.amount) bal from moves m join accounts a on a.id=m.account_id where m.office_id=oid() and a.type in('cash','bank') group by a.name,a.code,m.cur having sum(m.amount)<>0 order by a.code,m.cur) x),'[]')) $$;
create or replace function tktr.f_airline_report(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 with s as(select * from services where office_id=oid() and status<>'void' and date between day(p,'from') and day(p,'to') and supplier_cur=cur(p,'cur') and (id(p,'supplier') is null or supplier_id=id(p,'supplier')) and type='ticket'),
 t as(select s.status='refund' rf,v->>'code' code,(v->>'amount')::numeric a from s,jsonb_array_elements(s.taxes) v)
 select jsonb_build_object(
  'total',(select jsonb_build_object('sold',count(*) filter(where status<>'refund'),'refunded',count(*) filter(where status='refund'),'base',coalesce(sum(base) filter(where status<>'refund'),0),'base_ref',coalesce(sum(base) filter(where status='refund'),0),'comm',coalesce(sum(comm),0),'extra',coalesce(sum(extra),0),'penalty',coalesce(sum(penalty),0),'tax',coalesce(sum(tax),0),'due',coalesce(sum(due_supplier),0)) from s),
  'taxes',coalesce((select jsonb_agg(x order by x.code) from(select code,coalesce(sum(a) filter(where not rf),0) issued,coalesce(sum(a) filter(where rf),0) returned from t group by code) x),'[]'),
  'airlines',coalesce((select jsonb_agg(x order by x.due desc) from(select coalesce(substring(doc_no from '^(\d{3})-'),'—') code,count(*) filter(where status<>'refund') sold,count(*) filter(where status='refund') refunded,sum(due_supplier) due from s group by 1) x),'[]')) $$;
create or replace function tktr.f_profit(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select jsonb_build_object('rows',coalesce(jsonb_agg(x order by x.code,x.cur),'[]')) from(select a.code,a.name,a.type,a.sys,m.cur,-sum(m.amount) amount from moves m join accounts a on a.id=m.account_id
  where m.office_id=oid() and m.date between day(p,'from') and day(p,'to') and (a.type='expense' or a.sys in('sales','purchases','sales_ret','purch_ret','discount')) group by a.code,a.name,a.type,a.sys,m.cur having sum(m.amount)<>0) x $$;
create or replace function tktr.f_audit(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 with pg as(select * from audit where office_id=oid() order by id desc limit least(greatest(num(p,'limit')::int,1),200) offset greatest(num(p,'offset')::int,0))
 select jsonb_build_object('total',(select count(*) from audit where office_id=oid()),'rows',coalesce((select jsonb_agg(to_jsonb(pg)-'office_id'-'user_id' order by id desc) from pg),'[]')) $$;
create or replace function tktr.f_backup(p jsonb) returns jsonb language plpgsql stable security definer set search_path=tktr,pg_temp as $$
declare t text; r jsonb:='{}'; x jsonb; begin foreach t in array array['accounts','services','refunds','refund_events','entries','invoices','settlements','rates','hotels','employees','payroll'] loop
  execute format('select coalesce(jsonb_agg(to_jsonb(q)-''office_id''),''[]'') from tktr.%I q where office_id=$1',t) into x using oid(); r:=r||jsonb_build_object(t,x); end loop; return r; end $$;

-- ===== الفنادق =====
create or replace function tktr.f_hotels(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select jsonb_build_object('rows',coalesce(jsonb_agg(to_jsonb(h)-'office_id'-'op_id'||jsonb_build_object('bookings',coalesce(b.k,0),'nights',coalesce(b.n,0),'upcoming',coalesce(b.u,0)) order by h.name),'[]'))
 from hotels h left join(select hotel_id,count(*) k,sum((check_out-check_in)*coalesce(rooms,1)) n,count(*) filter(where check_in>=current_date) u from services where office_id=oid() and status in('new','change') and hotel_id is not null
   and not exists(select 1 from refunds r where r.service_id=services.id and r.kind='full' and r.stage in('approved','received','paid')) group by 1) b on b.hotel_id=h.id
 where h.office_id=oid() and (h.name ilike like_q(p) or h.city ilike like_q(p) or h.country ilike like_q(p)) $$;
create or replace function tktr.f_save_hotel(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare i uuid:=id(p,'id'); nm text:=btrim(coalesce(p->>'name','')); st int:=nullif(num(p,'stars')::int,0); begin
  if nm='' then raise exception 'اكتب اسم الفندق'; end if;
  if st not between 1 and 7 then raise exception 'النجوم من 1 إلى 7'; end if;
  if exists(select 1 from hotels where office_id=oid() and lower(name)=lower(nm) and coalesce(lower(city),'')=coalesce(lower(btrim(p->>'city')),'') and hotels.id is distinct from i and op_id is distinct from id(p,'op_id')) then raise exception 'هذا الفندق مسجّل في نفس المدينة'; end if;
  if i is null then insert into hotels(office_id,name,city,country,stars,phone,email,contact,note,op_id) values(oid(),left(nm,160),left(btrim(p->>'city'),80),left(p->>'country',80),st,left(norm(p->>'phone'),40),left(p->>'email',120),left(p->>'contact',120),left(p->>'note',300),id(p,'op_id'))
    on conflict(office_id,op_id) do update set name=excluded.name returning hotels.id into i;
  else update hotels h set name=left(nm,160),city=left(btrim(p->>'city'),80),country=left(p->>'country',80),stars=st,phone=left(norm(p->>'phone'),40),email=left(p->>'email',120),contact=left(p->>'contact',120),note=left(p->>'note',300),active=coalesce((p->>'active')::boolean,true) where h.id=i and office_id=oid();
    if not found then raise exception 'الفندق غير موجود'; end if; end if;
  return jsonb_build_object('id',i); end $$;

-- ===== الموظفون والرواتب =====
create or replace function tktr.f_employees(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 select jsonb_build_object('rows',coalesce((select jsonb_agg(to_jsonb(e)-'office_id'-'op_id'||jsonb_build_object('bal',coalesce((select jsonb_object_agg(cur,b) from(select m.cur,sum(m.amount) b from moves m where m.office_id=oid() and m.account_id=e.account_id group by m.cur having sum(m.amount)<>0) x),'{}'),
   'paid',(select jsonb_build_object('id',y.id,'net',y.net,'cur',y.cur) from payroll y where y.employee_id=e.id and not y.void and y.month=date_trunc('month',coalesce(day(p,'month'),current_date))::date)) order by e.name) from employees e where e.office_id=oid()),'[]'),
 'history',coalesce((select jsonb_agg(z order by z.month desc,z.name) from(select y.id,y.month,e.name,y.gross,y.bonus,y.deduction,y.advance,y.net,y.cur,y.note,y.void from payroll y join employees e on e.id=y.employee_id where y.office_id=oid() order by y.month desc,e.name limit 200) z),'[]')) $$;
create or replace function tktr.f_save_employee(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare i uuid:=id(p,'id'); a uuid; nm text:=btrim(coalesce(p->>'name','')); sal numeric:=round(num(p,'salary'),3); begin
  if nm='' then raise exception 'اكتب اسم الموظف'; end if; if sal<0 then raise exception 'الراتب لا يكون سالبًا'; end if;
  if i is null then
    select e.id into i from employees e where office_id=oid() and op_id=id(p,'op_id'); if found then return jsonb_build_object('id',i); end if;
    select x.id into a from accounts x where office_id=oid() and type='customer' and lower(name)=lower(nm);
    if a is not null and exists(select 1 from employees where account_id=a) then raise exception 'هذا الموظف مسجّل مسبقًا'; end if;
    if a is null then insert into accounts(office_id,code,name,type,class,phone) values(oid(),next_no('account'),left(nm,160),'customer','موظفو الشركة',norm(p->>'phone')) returning accounts.id into a; end if;
    insert into employees(office_id,account_id,name,job,phone,hired,salary,cur,note,op_id) values(oid(),a,left(nm,160),left(p->>'job',80),left(norm(p->>'phone'),40),day(p,'hired'),sal,cur(p,'cur'),left(p->>'note',300),id(p,'op_id')) returning employees.id into i;
  else update employees e set name=left(nm,160),job=left(p->>'job',80),phone=left(norm(p->>'phone'),40),hired=day(p,'hired'),salary=sal,cur=tktr.cur(p,'cur'),note=left(p->>'note',300),active=coalesce((p->>'active')::boolean,true) where e.id=i and office_id=oid();
    if not found then raise exception 'الموظف غير موجود'; end if; end if;
  return jsonb_build_object('id',i); end $$;
create or replace function tktr.f_pay_salary(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare e employees; y uuid; g numeric:=round(num(p,'gross'),3); b numeric:=round(num(p,'bonus'),3); x numeric:=round(num(p,'deduction'),3); v numeric:=round(num(p,'advance'),3); n numeric; owed numeric; m date; d date; sal uuid; ca uuid; t text; begin
  select id into y from payroll where office_id=oid() and op_id=id(p,'op_id'); if found then return jsonb_build_object('id',y); end if;
  select * into e from employees where employees.id=id(p,'employee_id') and office_id=oid() for update; if not found then raise exception 'الموظف غير موجود'; end if;
  d:=chk_date(day(p,'date')); m:=date_trunc('month',day(p,'month'))::date; if m is null then raise exception 'اختر شهر الراتب'; end if;
  if g<=0 or b<0 or x<0 or v<0 then raise exception 'راجع المبالغ'; end if; n:=g+b-x-v; if n<0 then raise exception 'الخصومات أكبر من الراتب'; end if;
  if exists(select 1 from payroll where employee_id=e.id and month=m and not void) then raise exception 'راتب هذا الشهر مصروف مسبقًا'; end if;
  select coalesce(sum(amount),0) into owed from moves where office_id=oid() and account_id=e.account_id and moves.cur=e.cur; if v>0 and v>owed then raise exception 'السلفة المتبقية على الموظف % فقط',greatest(owed,0); end if;
  select id into sal from accounts where office_id=oid() and type='expense' and name='رواتب' and active limit 1; if sal is null then raise exception 'أضف بند مصروف باسم «رواتب» من الخزائن'; end if;
  insert into payroll(office_id,employee_id,month,gross,bonus,deduction,advance,net,cur,note,op_id,created_by) values(oid(),e.id,m,g,b,x,v,n,e.cur,left(p->>'note',300),id(p,'op_id'),auth.uid()) returning payroll.id into y;
  t:='راتب '||to_char(m,'YYYY-MM')||' · '||e.name;
  if n>0 then ca:=acc(id(p,'cash'),'{cash,bank}'); insert into entries(office_id,no,date,kind,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,payroll_id,created_by) values(oid(),next_no('entry'),d,'expense',t,ca,sal,n,e.cur,n,e.cur,y,auth.uid()); end if;
  if v>0 then insert into entries(office_id,no,date,kind,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,payroll_id,created_by) values(oid(),next_no('entry'),d,'journal','خصم سلفة من '||t,e.account_id,sal,v,e.cur,v,e.cur,y,auth.uid()); end if;
  return jsonb_build_object('id',y,'net',n); end $$;
create or replace function tktr.f_void_salary(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare y payroll; w text:=left(btrim(coalesce(p->>'reason','')),200); d date; begin
  if w='' then raise exception 'اكتب سبب الإلغاء'; end if;
  select * into y from payroll where payroll.id=id(p,'id') and office_id=oid() for update; if not found or y.void then raise exception 'الراتب غير موجود أو ملغى'; end if;
  for d in select date from entries where payroll_id=y.id loop perform chk_date(d); end loop;
  if exists(select 1 from entries where payroll_id=y.id and (settle_c is not null or settle_d is not null)) then raise exception 'خصم السلفة داخل تسوية. ألغِ التسوية أولًا'; end if;
  update entries set void=true,void_reason=w where payroll_id=y.id; update payroll set void=true,note=concat_ws(' | ',nullif(note,''),'سبب الإلغاء: '||w) where payroll.id=y.id; return '{}'; end $$;

-- ===== استيراد الحسابات والأرصدة: كله أو لا شيء =====
create or replace function tktr.f_import_accounts(p jsonb) returns jsonb language plpgsql security definer set search_path=tktr,pg_temp as $$
declare v jsonb; t text:=p->>'type'; a uuid; nm text; b record; amt numeric; made int:=0; used int:=0; bal int:=0; d date:=chk_date(day(p,'date')); c text; begin
  if t is null or t not in('customer','supplier') then raise exception 'اختر عملاء أو مزودين'; end if;
  if jsonb_typeof(p->'rows') is distinct from 'array' or jsonb_array_length(p->'rows') not between 1 and 3000 then raise exception 'عدد الأسطر يجب أن يكون بين 1 و3000'; end if;
  for v in select * from jsonb_array_elements(p->'rows') loop
    nm:=left(btrim(coalesce(v->>'name','')),160); if nm='' then raise exception 'يوجد سطر بلا اسم'; end if; a:=null;
    select id into a from accounts where office_id=oid() and type=t and lower(name)=lower(nm);
    if a is null then insert into accounts(office_id,code,name,type,class,phone,email,address,note) values(oid(),next_no('account'),nm,t,left(v->>'class',60),left(norm(v->>'phone'),40),left(v->>'email',120),left(v->>'address',200),left(v->>'note',300)) returning id into a; made:=made+1; else used:=used+1; end if;
    for b in select key,value from jsonb_each(case when jsonb_typeof(v->'bal')='object' then v->'bal' else '{}' end) loop
      c:=cur(jsonb_build_object('c',b.key),'c'); amt:=round(num(jsonb_build_object('n',b.value#>>'{}'),'n'),3); continue when amt=0;
      if exists(select 1 from entries where office_id=oid() and kind='opening' and not void and a in(credit_id,debit_id) and credit_cur=c) then raise exception 'للحساب «%» رصيد افتتاحي سابق بعملة %. ألغِه أولًا أو احذف السطر',nm,c; end if;
      insert into entries(office_id,no,date,kind,statement,credit_id,debit_id,credit,credit_cur,debit,debit_cur,created_by)
      values(oid(),next_no('entry'),d,'opening','رصيد افتتاحي منقول',case when amt>0 then sys('opening') else a end,case when amt>0 then a else sys('opening') end,abs(amt),c,abs(amt),c,auth.uid()); bal:=bal+1;
    end loop;
  end loop; return jsonb_build_object('made',made,'matched',used,'balances',bal); end $$;

-- ===== تقرير TJQ المفصل =====
create or replace function tktr.f_tjq(p jsonb) returns jsonb language sql stable security definer set search_path=tktr,pg_temp as $$
 with s as(select x.*,coalesce((select case when o.base<>0 then round(o.comm/o.base*100,1) end from services o where o.id=x.original_id),case when x.base<>0 then round(x.comm/x.base*100,1) end,0) pct
   from services x where x.office_id=oid() and x.type='ticket' and x.status<>'void' and x.date between day(p,'from') and day(p,'to') and x.supplier_cur=cur(p,'cur') and (id(p,'supplier') is null or x.supplier_id=id(p,'supplier')) and (coalesce(p->>'airline','')='' or x.doc_no like norm(p->>'airline')||'-%')),
 t as(select s.status,v->>'code' code,(v->>'amount')::numeric a from s,jsonb_array_elements(s.taxes) v),
 f as(select r.* from refunds r join s on s.id=r.result_id)
 select jsonb_build_object(
  'rates',coalesce((select jsonb_agg(x order by x.pct desc) from(select pct,coalesce(sum(base) filter(where status<>'refund'),0) base,coalesce(sum(base) filter(where status='refund'),0) base_ref,sum(comm) comm,sum(base)-sum(comm) net from s group by pct) x),'[]'),
  'taxes',coalesce((select jsonb_agg(x order by x.code) from(select code,coalesce(sum(a) filter(where status='new'),0) nw,coalesce(sum(a) filter(where status='change'),0) ex,coalesce(sum(a) filter(where status='refund'),0) rf from t group by code) x),'[]'),
  'sum',(select jsonb_build_object('new',count(*) filter(where status='new'),'change',count(*) filter(where status='change'),'refund',count(*) filter(where status='refund'),'extra',coalesce(sum(extra),0),'change_fee',coalesce(sum(penalty) filter(where status='change'),0),'other_fee',coalesce(sum(penalty) filter(where status='new'),0),'ref_fee',coalesce(sum(penalty) filter(where status='refund'),0),'due',coalesce(sum(due_supplier),0)) from s),
  'fees',(select jsonb_build_object('cp',coalesce(sum(penalty),0),'used',coalesce(sum(used),0),'noshow',coalesce(sum(noshow),0),'nonref',coalesce(sum(nonref),0)) from f),
  'airlines',coalesce((select jsonb_agg(x order by x.due desc) from(select coalesce(substring(doc_no from '^(\d{3})-'),'—') code,count(*) filter(where status<>'refund') sold,count(*) filter(where status='refund') refunded,sum(base) base,sum(tax) tax,sum(comm) comm,sum(due_supplier) due from s group by 1) x),'[]'),
  'days',coalesce((select jsonb_agg(x order by x.date) from(select date,count(*) filter(where status<>'refund') sold,count(*) filter(where status='refund') refunded,sum(base) base,sum(tax) tax,sum(comm) comm,sum(due_supplier) due from s group by date) x),'[]'),
  'items',coalesce((select jsonb_agg(x order by x.date,x.no) from(select id,no,date,status,doc_no,ref,pax,route,base,tax,comm,pct,penalty,due_supplier due from s order by date,no limit 3000) x),'[]')) $$;

-- ===== الباب الوحيد =====
create or replace function public.tkt(fn text,p jsonb default '{}') returns jsonb language plpgsql volatile security definer set search_path=tktr,pg_temp as $$
declare need text; r jsonb; begin
  if auth.uid() is null then raise exception 'سجّل الدخول أولًا' using errcode='28000'; end if;
  if fn not in('me','join') then
    select perm into need from api where api.fn=tkt.fn;
    if need is null then raise exception 'عملية غير معروفة'; end if;
    if not can(need) then raise exception 'لا تملك صلاحية هذه العملية' using errcode='42501'; end if;
  end if;
  execute format('select tktr.%I($1)','f_'||fn) into r using coalesce(p,'{}'); return r; end $$;
revoke all on function public.tkt(text,jsonb) from public;
do $$ begin
  if exists(select 1 from pg_roles where rolname='anon') then execute 'revoke all on function public.tkt(text,jsonb) from anon'; end if;
  execute 'grant execute on function public.tkt(text,jsonb) to authenticated';
end $$;
revoke all on all functions in schema tktr from public; revoke all on all tables in schema tktr from public;

-- كود التفعيل الأول: يظهر في نتيجة التشغيل. استعمله مرة واحدة لإنشاء مكتبك، وهو المكتب المالك.
insert into tktr.codes(code,kind,label,expires_at) select tktr.rnd_code(),'office','المكتب المالك',now()+interval '30 days'
 where not exists(select 1 from tktr.offices) and not exists(select 1 from tktr.codes where kind='office' and used_by is null and expires_at>now());
select code as "كود إنشاء مكتبك" from tktr.codes where kind='office' and used_by is null and expires_at>now();
