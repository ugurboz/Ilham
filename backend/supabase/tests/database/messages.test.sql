-- Sabitlenmiş mesaj kuralları: erişim, dört göz, push sınırları, iş kuyruğu, denetim kaydı, feed görünümü.
begin;
create extension if not exists pgtap with schema extensions;
select plan(28);

-- İki yönetici (Uğur = A, Ufuk = B) ve yönetici olmayan bir kullanıcı (C).
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.invalid'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.invalid');
insert into public.admins (user_id, display_name) values
  ('00000000-0000-0000-0000-00000000000a', 'A'),
  ('00000000-0000-0000-0000-00000000000b', 'B');

create function pg_temp.act_as(who text, aal text default 'aal2') returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-00000000000' || who, 'role', 'authenticated', 'aal', aal)::text, true);
end $$;

create function pg_temp.as_postgres() returns void language plpgsql as $$
begin
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claims', '', true);
end $$;

-- ---------------------------------------------------------------- erişim

select pg_temp.as_postgres();
set local role anon;
select throws_ok($$ select * from public.messages $$, '42501', null, 'anon mesajları okuyamaz');
select throws_ok($$ select * from public.push_devices $$, '42501', null, 'anon cihaz jetonlarını okuyamaz');
reset role;

select pg_temp.act_as('a', 'aal1');
select throws_ok(
  $$ insert into public.messages (kind, body, starts_at, ends_at) values ('message', 'x', now(), now() + interval '1 day') $$,
  '42501', null, 'MFA''sız (aal1) yönetici mesaj ekleyemez');

select pg_temp.act_as('c');
select is((select count(*) from public.messages)::int, 0, 'yönetici olmayan kullanıcı hiçbir şey görmez');
select throws_ok(
  $$ insert into public.messages (kind, body, starts_at, ends_at) values ('message', 'x', now(), now() + interval '1 day') $$,
  '42501', null, 'yönetici olmayan kullanıcı mesaj ekleyemez');

-- ---------------------------------------------------------------- dört göz

select pg_temp.act_as('a');
insert into public.messages (id, kind, title, body, starts_at, ends_at)
values ('10000000-0000-0000-0000-000000000001', 'message', 'Başımız sağ olsun', 'Taziye metni',
        now(), now() + interval '1 day');
select is((select created_by from public.messages where id = '10000000-0000-0000-0000-000000000001'),
          '00000000-0000-0000-0000-00000000000a'::uuid, 'yazar oturumdaki yönetici');

select throws_ok(
  $$ update public.messages set status = 'approved' where id = '10000000-0000-0000-0000-000000000001' $$,
  '23514', 'Önce onaya gönderilmeli', 'taslak doğrudan onaylanamaz');

update public.messages set status = 'pending_approval' where id = '10000000-0000-0000-0000-000000000001';
select throws_ok(
  $$ update public.messages set status = 'approved' where id = '10000000-0000-0000-0000-000000000001' $$,
  '23514', 'Dört göz kuralı: mesajı yazan değil, diğer yönetici onaylar', 'yazar kendi mesajını onaylayamaz');

select pg_temp.act_as('b');
update public.messages set status = 'approved' where id = '10000000-0000-0000-0000-000000000001';
select is((select approved_by from public.messages where id = '10000000-0000-0000-0000-000000000001'),
          '00000000-0000-0000-0000-00000000000b'::uuid, 'diğer yönetici onaylar');

select throws_ok(
  $$ update public.messages set body = 'değişti' where id = '10000000-0000-0000-0000-000000000001' $$,
  '23514', 'Yayındaki mesajı düzenlemek için önce taslağa alın', 'yayındaki metin onaysız değişemez');

update public.messages set status = 'draft', body = 'Düzeltilmiş taziye metni'
where id = '10000000-0000-0000-0000-000000000001';
select is((select (revision, approved_by is null)::text from public.messages
           where id = '10000000-0000-0000-0000-000000000001'), '(2,t)', 'düzenleme revizyonu artırır, onayı düşürür');

select throws_ok(
  $$ update public.messages set approved_by = '00000000-0000-0000-0000-00000000000b'
     where id = '10000000-0000-0000-0000-000000000001' $$,
  '23514', null, 'onay alanı elle yazılamaz');

-- Kütüphaneden seçilmiş, yalnızca uygulamada gösterilen ayet onaysız yayınlanabilir.
select pg_temp.act_as('a');
insert into public.messages (id, kind, body, reference, content_ref, starts_at, ends_at)
values ('10000000-0000-0000-0000-000000000002', 'verse', 'Ayet metni', 'Bakara 2:155', 'v-0155',
        now(), now() + interval '1 day');
update public.messages set status = 'approved' where id = '10000000-0000-0000-0000-000000000002';
select is((select status from public.messages where id = '10000000-0000-0000-0000-000000000002'), 'approved',
          'kütüphane ayeti (push yok) yazarınca yayınlanabilir');

-- ---------------------------------------------------------------- push kuralları

-- 02:00 İstanbul (23:00 UTC önceki gün) — sessiz saat.
insert into public.messages (id, kind, body, starts_at, ends_at, push, push_at, status)
values ('10000000-0000-0000-0000-000000000003', 'message', 'Gece push', '2030-01-01 22:00+00', '2030-01-02 22:00+00',
        true, '2030-01-01 23:00+00', 'pending_approval');
select pg_temp.act_as('b');
select throws_ok(
  $$ update public.messages set status = 'approved' where id = '10000000-0000-0000-0000-000000000003' $$,
  '23514', 'Push 23:00–07:00 arasında gönderilmez (acil değilse)', 'sessiz saatte push onaylanmaz');

select pg_temp.act_as('a');
update public.messages set status = 'draft', urgent = true where id = '10000000-0000-0000-0000-000000000003';
update public.messages set status = 'pending_approval' where id = '10000000-0000-0000-0000-000000000003';
select pg_temp.act_as('b');
update public.messages set status = 'approved' where id = '10000000-0000-0000-0000-000000000003';
select is((select status from public.messages where id = '10000000-0000-0000-0000-000000000003'), 'approved',
          'acil push sessiz saatte onaylanabilir');

select is((select (state, revision)::text from public.push_jobs
           where message_id = '10000000-0000-0000-0000-000000000003'), '(queued,2)', 'onaylı push iş kuyruğuna girer (tek düzenleme → revizyon 2)');

-- Aynı gün ikinci (acil olmayan) push.
select pg_temp.act_as('a');
insert into public.messages (id, kind, body, starts_at, ends_at, push, push_at, status)
values ('10000000-0000-0000-0000-000000000004', 'message', 'İkinci push', '2030-01-02 06:00+00', '2030-01-02 20:00+00',
        true, '2030-01-02 09:00+00', 'pending_approval');
select pg_temp.act_as('b');
select throws_ok(
  $$ update public.messages set status = 'approved' where id = '10000000-0000-0000-0000-000000000004' $$,
  '23514', 'Günde en fazla bir duyuru push''u (acil değilse)', 'günde ikinci push onaylanmaz');

-- Geri çekme bekleyen push'u iptal eder ve mesajı kilitler.
update public.messages set status = 'retracted' where id = '10000000-0000-0000-0000-000000000003';
select is((select state from public.push_jobs where message_id = '10000000-0000-0000-0000-000000000003'), 'cancelled',
          'geri çekme bekleyen push''u iptal eder');
select is((select retracted_by from public.messages where id = '10000000-0000-0000-0000-000000000003'),
          '00000000-0000-0000-0000-00000000000b'::uuid, 'geri çeken kaydedilir');
select throws_ok(
  $$ update public.messages set status = 'draft' where id = '10000000-0000-0000-0000-000000000003' $$,
  '23514', 'Geri çekilmiş mesaj değiştirilemez', 'geri çekilen mesaj kilitli');

select throws_ok(
  $$ delete from public.messages where id = '10000000-0000-0000-0000-000000000001' $$,
  '42501', null, 'mesaj silinemez (geri çekilir)');

-- ---------------------------------------------------------------- kısıtlar

select pg_temp.act_as('a');
select throws_ok(
  $$ insert into public.messages (kind, body, starts_at, ends_at) values ('message', '   ', now(), now() + interval '1 hour') $$,
  '23514', null, 'boş metin reddedilir');
select throws_ok(
  $$ insert into public.messages (kind, body, starts_at, ends_at, widget_mode)
     values ('message', 'x', now(), now() + interval '1 hour', 'until') $$,
  '23514', null, 'widget "until" modu bitiş saati ister');
select throws_ok(
  $$ insert into public.messages (kind, body, starts_at, ends_at) values ('message', 'x', now(), now() - interval '1 hour') $$,
  '23514', null, 'bitiş başlangıçtan önce olamaz');

-- ---------------------------------------------------------------- denetim kaydı

select is((select count(*) from public.message_events where message_id = '10000000-0000-0000-0000-000000000001')::int, 4,
          'her başarılı adım denetim kaydına yazılır (reddedilen denemeler geri alınır)');
select is((select array_agg(action order by id)::text from public.message_events
           where message_id = '10000000-0000-0000-0000-000000000001'),
          '{created,submitted,approved,unpublished}', 'denetim kaydı adımları sırayla');
select throws_ok($$ delete from public.message_events $$, '42501', null, 'denetim kaydı silinemez');

-- ---------------------------------------------------------------- feed görünümü

select pg_temp.as_postgres();
set local role service_role;
select is((select array_agg(id::text order by id) from private.feed_items),
          array['10000000-0000-0000-0000-000000000002'], 'feed yalnızca onaylı ve bitmemiş mesajları içerir');
reset role;

select * from finish();
rollback;
