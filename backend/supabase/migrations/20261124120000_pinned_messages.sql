-- Sabitlenmiş mesajlar: yönetici paneli → feed/v1/pinned.json → uygulama, widget, saat, push.
--
-- İlkeler
-- * Uygulama tablolara hiç erişmez (anon hiçbir şey okuyamaz); yalnızca Edge Function'ın ürettiği statik feed'i okur.
-- * Yönetici kuralları yalnızca TOTP doğrulanmış (aal2) oturumda geçerlidir.
-- * Dört göz: serbest mesaj ve her push, onu yazmayan ikinci yönetici onaylamadan yayına çıkamaz. Kural SQL'de
--   (tetikleyici) uygulanır; panel atlatılsa bile geçerlidir. Yanlış bir dini push geri alınamaz.
-- * Her değişiklik silinemeyen denetim kaydına yazılır.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated, service_role;

-- ------------------------------------------------------------------ yöneticiler

create table public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 60),
  created_at timestamptz not null default now()
);
comment on table public.admins is 'Panel kullanıcıları. Ekleme yalnızca service_role ile (davet).';

-- Oturum sahibi yönetici mi ve MFA (aal2) ile mi girdi. Politika içinde (select ...) ile bir kez değerlendirilir.
create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select auth.jwt() ->> 'aal') = 'aal2', false)
     and exists (select 1 from public.admins a where a.user_id = (select auth.uid()));
$$;
revoke all on function private.is_admin() from public, anon;
grant execute on function private.is_admin() to authenticated;

-- ------------------------------------------------------------------ mesajlar

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('verse', 'hadith', 'message')),
  title text check (char_length(title) <= 80),
  body text not null check (char_length(body) between 1 and 600 and btrim(body) <> ''),
  arabic text check (char_length(arabic) <= 1000),
  reference text check (char_length(reference) <= 120),
  attribution text check (char_length(attribution) <= 120),
  -- Uygulamaya gömülü kütüphaneden seçildiyse (ör. "h-0123"); metin kütüphanedekiyle aynıdır.
  content_ref text check (char_length(content_ref) <= 40),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  priority smallint not null default 0 check (priority between -10 and 10),
  show_app boolean not null default true,
  widget_mode text not null default 'none' check (widget_mode in ('none', 'window', 'until')),
  widget_until timestamptz,
  show_watch boolean not null default false,
  push boolean not null default false,
  push_at timestamptz,
  -- Sessiz saat (23–07) ve günlük sınırı aşabilir; yalnızca afet gibi durumlar için.
  urgent boolean not null default false,
  status text not null default 'draft'
    check (status in ('draft', 'pending_approval', 'approved', 'retracted')),
  revision integer not null default 1,
  created_by uuid not null default auth.uid() references public.admins (user_id),
  approved_by uuid references public.admins (user_id),
  approved_at timestamptz,
  retracted_by uuid references public.admins (user_id),
  retracted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint messages_window check (ends_at > starts_at),
  constraint messages_window_max check (ends_at - starts_at <= interval '31 days'),
  constraint messages_widget_until check (
    widget_mode <> 'until' or (widget_until is not null and widget_until > starts_at)
  ),
  constraint messages_push_time check (
    not push or (push_at is not null and push_at >= starts_at and push_at < ends_at)
  ),
  constraint messages_visible_somewhere check (show_app or widget_mode <> 'none' or show_watch or push)
);
comment on table public.messages is 'Panelden yayınlanan ayet/hadis/mesaj. Durum: draft → pending_approval → approved; her an retracted.';

create index messages_live_idx on public.messages (ends_at) where status = 'approved';
create index messages_created_by_idx on public.messages (created_by);
create index messages_approved_by_idx on public.messages (approved_by);
create index messages_retracted_by_idx on public.messages (retracted_by);

-- Onay gerektirir mi: serbest mesaj, push ya da kütüphaneden seçilmemiş metin.
create or replace function private.requires_approval(m public.messages)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select m.kind = 'message' or m.push or m.content_ref is null;
$$;

-- Durum makinesi + dört göz + push kuralları. Panel atlatılsa da geçerlidir.
create or replace function private.messages_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
  content_changed boolean;
  istanbul_hour int;
  same_day_pushes int;
begin
  if tg_op = 'INSERT' then
    if new.status not in ('draft', 'pending_approval') then
      raise exception 'Yeni mesaj taslak ya da onay bekliyor olarak eklenir' using errcode = 'check_violation';
    end if;
    new.created_by := coalesce(actor, new.created_by);
    new.approved_by := null;
    new.approved_at := null;
    new.revision := 1;
    return new;
  end if;

  if old.status = 'retracted' then
    raise exception 'Geri çekilmiş mesaj değiştirilemez' using errcode = 'check_violation';
  end if;
  if new.created_by <> old.created_by then
    raise exception 'Mesajın yazarı değiştirilemez' using errcode = 'check_violation';
  end if;

  content_changed := (new.kind, new.title, new.body, new.arabic, new.reference, new.attribution, new.content_ref,
                      new.starts_at, new.ends_at, new.priority, new.show_app, new.widget_mode, new.widget_until,
                      new.show_watch, new.push, new.push_at, new.urgent)
                     is distinct from
                     (old.kind, old.title, old.body, old.arabic, old.reference, old.attribution, old.content_ref,
                      old.starts_at, old.ends_at, old.priority, old.show_app, old.widget_mode, old.widget_until,
                      old.show_watch, old.push, old.push_at, old.urgent);

  if content_changed then
    -- Onaylı metin onaysız değişemez: düzenleme onayı düşürür.
    if old.status = 'approved' and new.status = 'approved' then
      raise exception 'Yayındaki mesajı düzenlemek için önce taslağa alın' using errcode = 'check_violation';
    end if;
    new.revision := old.revision + 1;
  end if;

  if new.status is distinct from old.status then
    case new.status
      when 'retracted' then
        new.retracted_by := actor;
        new.retracted_at := now();
      when 'draft', 'pending_approval' then
        new.approved_by := null;
        new.approved_at := null;
      when 'approved' then
        if private.requires_approval(new) then
          if old.status <> 'pending_approval' then
            raise exception 'Önce onaya gönderilmeli' using errcode = 'check_violation';
          end if;
          if actor is null or actor = new.created_by then
            raise exception 'Dört göz kuralı: mesajı yazan değil, diğer yönetici onaylar' using errcode = 'check_violation';
          end if;
        end if;
        if new.push then
          istanbul_hour := extract(hour from new.push_at at time zone 'Europe/Istanbul');
          if not new.urgent and (istanbul_hour >= 23 or istanbul_hour < 7) then
            raise exception 'Push 23:00–07:00 arasında gönderilmez (acil değilse)' using errcode = 'check_violation';
          end if;
          select count(*) into same_day_pushes
          from public.messages other
          where other.id <> new.id and other.status = 'approved' and other.push
            and (other.push_at at time zone 'Europe/Istanbul')::date = (new.push_at at time zone 'Europe/Istanbul')::date;
          if not new.urgent and same_day_pushes > 0 then
            raise exception 'Günde en fazla bir duyuru push''u (acil değilse)' using errcode = 'check_violation';
          end if;
        end if;
        new.approved_by := actor;
        new.approved_at := now();
      else
        null;
    end case;
  elsif new.approved_by is distinct from old.approved_by or new.approved_at is distinct from old.approved_at
     or new.retracted_by is distinct from old.retracted_by then
    raise exception 'Onay/geri çekme alanları yalnızca durum değişiminde yazılır' using errcode = 'check_violation';
  end if;

  new.updated_at := now();
  return new;
end;
$$;

create trigger messages_guard
  before insert or update on public.messages
  for each row execute function private.messages_guard();

-- ------------------------------------------------------------------ denetim kaydı (yalnızca ekleme)

create table public.message_events (
  id bigint generated always as identity primary key,
  message_id uuid not null references public.messages (id) on delete cascade,
  actor uuid,
  action text not null check (action in ('created', 'updated', 'submitted', 'approved', 'unpublished', 'retracted')),
  revision integer not null,
  snapshot jsonb not null,
  at timestamptz not null default now()
);
create index message_events_message_idx on public.message_events (message_id, at);

create or replace function private.messages_audit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  action text;
begin
  if tg_op = 'INSERT' then
    action := 'created';
  elsif new.status is distinct from old.status then
    action := case new.status
      when 'pending_approval' then 'submitted'
      when 'approved' then 'approved'
      when 'retracted' then 'retracted'
      else 'unpublished'
    end;
  else
    action := 'updated';
  end if;
  insert into public.message_events (message_id, actor, action, revision, snapshot)
  values (new.id, (select auth.uid()), action, new.revision, to_jsonb(new));
  return new;
end;
$$;
revoke all on function private.messages_audit() from public, anon, authenticated;

create trigger messages_audit
  after insert or update on public.messages
  for each row execute function private.messages_audit();

-- ------------------------------------------------------------------ push

-- Anonim cihaz jetonları: kullanıcı kimliği yok, konum yok. Yalnızca register-device fonksiyonu (service_role) yazar.
create table public.push_devices (
  token text primary key check (token ~ '^[0-9a-f]{64,200}$'),
  environment text not null check (environment in ('sandbox', 'production')),
  app_version text check (char_length(app_version) <= 20),
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  invalid_at timestamptz
);
create index push_devices_active_idx on public.push_devices (environment) where invalid_at is null;

create table public.push_jobs (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null unique references public.messages (id) on delete cascade,
  revision integer not null,
  scheduled_at timestamptz not null,
  state text not null default 'queued' check (state in ('queued', 'sending', 'done', 'cancelled', 'failed')),
  sent integer not null default 0,
  failed integer not null default 0,
  started_at timestamptz,
  finished_at timestamptz,
  error text
);
create index push_jobs_due_idx on public.push_jobs (scheduled_at) where state = 'queued';

-- Onaylanan push'lu mesaj için iş kuyruğa girer; onay düşer ya da geri çekilirse bekleyen iş iptal edilir.
create or replace function private.messages_push_jobs()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'approved' and new.push then
    insert into public.push_jobs (message_id, revision, scheduled_at)
    values (new.id, new.revision, new.push_at)
    on conflict (message_id) do update
      set revision = excluded.revision, scheduled_at = excluded.scheduled_at, state = 'queued',
          sent = 0, failed = 0, started_at = null, finished_at = null, error = null
      where public.push_jobs.state in ('queued', 'cancelled');
  elsif tg_op = 'UPDATE' and old.status = 'approved' then
    update public.push_jobs set state = 'cancelled', finished_at = now()
    where message_id = new.id and state = 'queued';
  end if;
  return new;
end;
$$;
revoke all on function private.messages_push_jobs() from public, anon, authenticated;

create trigger messages_push_jobs
  after insert or update on public.messages
  for each row execute function private.messages_push_jobs();

-- ------------------------------------------------------------------ feed görünümü (yalnızca service_role)

-- publish-feed fonksiyonunun okuduğu öğeler: onaylı, bitmemiş, en fazla 10. Uygulama sözleşmesi: docs/pinned-feed.md
create view private.feed_items
with (security_invoker = true)
as
select id, revision, kind, title, body, arabic, reference, attribution, starts_at, ends_at, priority,
       show_app, widget_mode, widget_until, show_watch, push
from public.messages
where status = 'approved' and ends_at > now()
order by starts_at, id
limit 10;
revoke all on private.feed_items from public, anon, authenticated;
grant select on private.feed_items to service_role;

-- ------------------------------------------------------------------ erişim kuralları

alter table public.admins enable row level security;
alter table public.messages enable row level security;
alter table public.message_events enable row level security;
alter table public.push_devices enable row level security;
alter table public.push_jobs enable row level security;

revoke all on public.admins, public.messages, public.message_events, public.push_devices, public.push_jobs from anon;
revoke all on public.push_devices from authenticated;
revoke insert, update, delete on public.admins, public.message_events, public.push_jobs from authenticated;
revoke delete on public.messages from authenticated; -- silme yok: geri çekilir

create policy admins_read on public.admins
  for select to authenticated using ((select private.is_admin()));

create policy messages_read on public.messages
  for select to authenticated using ((select private.is_admin()));
create policy messages_insert on public.messages
  for insert to authenticated with check ((select private.is_admin()) and created_by = (select auth.uid()));
create policy messages_update on public.messages
  for update to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));

create policy message_events_read on public.message_events
  for select to authenticated using ((select private.is_admin()));

create policy push_jobs_read on public.push_jobs
  for select to authenticated using ((select private.is_admin()));
-- push_devices: politika yok → yalnızca service_role.
