-- ═══════════════════════════════════════════════════════════════════════
-- Liberal Music & Arts School — Online Music Video Competition 2026
-- Supabase setup for pages/event.html  (project zcfromaymurqaoayucis)
-- Run the whole file once in: Supabase dashboard → SQL Editor → New query → Run.
-- Safe to re-run (creates only what is missing; seed uses ON CONFLICT DO NOTHING).
--
-- BEFORE voting works you must also enable Google sign-in:
--   Authentication → Sign In / Providers → Google → Enable → paste the Google OAuth
--   Client ID (the same one that goes into CFG.GOOGLE_CLIENT_ID in event.html).
--
-- Security model: the voter signs in through Supabase Auth with their Google ID token,
-- so every function below reads the VERIFIED email from the session (auth.jwt()).
-- No function accepts an email parameter — votes cannot be cast for made-up emails.
-- ═══════════════════════════════════════════════════════════════════════

create table if not exists entries (
  entry_id     text primary key,            -- 'P01', 'D07' …
  student_name text not null,
  category     text not null,               -- e.g. 'piano_little', 'drum_rising'
  vote_count   integer not null default 0
);

create table if not exists voters (           -- the email lead list
  email      text primary key,
  name       text,
  opt_in     boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists likes (            -- one row per vote; "day" is the Singapore date
  id         bigserial primary key,
  email      text not null references voters(email),
  entry_id   text not null references entries(entry_id),
  day        date not null default (now() at time zone 'Asia/Singapore')::date,
  created_at timestamptz not null default now(),
  unique (email, entry_id, day)               -- one vote per entry per day
);
create index if not exists likes_email_day_idx on likes (email, day);

alter table entries enable row level security;
alter table voters  enable row level security;
alter table likes   enable row level security;

drop policy if exists "public read counts" on entries;
create policy "public read counts" on entries for select using (true);
-- voters / likes: no public policies. All writes go through the SECURITY DEFINER functions below.

-- Verified email of the signed-in voter (null when not signed in)
create or replace function voter_email() returns text
language sql stable as $$
  select nullif(lower(trim(auth.jwt() ->> 'email')), '')
$$;

create or replace function register_voter(p_name text, p_opt_in boolean)
returns void language plpgsql security definer set search_path = public as $$
declare v_email text := voter_email();
begin
  if v_email is null then return; end if;
  insert into voters(email, name, opt_in) values (v_email, p_name, coalesce(p_opt_in, false))
  on conflict (email) do update
    set name   = coalesce(nullif(excluded.name, ''), voters.name),
        opt_in = voters.opt_in or excluded.opt_in;
end $$;

create or replace function cast_like(p_entry text)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_email text := voter_email();
  v_day   date := (now() at time zone 'Asia/Singapore')::date;
  v_open  timestamptz := '2026-12-07 00:00:00+08';   -- voting window (SGT)
  v_close timestamptz := '2027-01-07 23:59:59+08';
begin
  if v_email is null then return 'auth'; end if;
  if now() < v_open or now() > v_close then return 'closed'; end if;
  if not exists (select 1 from entries where entry_id = p_entry) then return 'closed'; end if;
  -- one voter at a time, so the daily limit cannot be beaten by parallel requests
  perform pg_advisory_xact_lock(hashtext(v_email));
  if exists (select 1 from likes where email = v_email and entry_id = p_entry and day = v_day)
    then return 'already_today'; end if;
  if (select count(*) from likes where email = v_email and day = v_day) >= 20
    then return 'daily_limit'; end if;
  insert into voters(email) values (v_email) on conflict do nothing;
  insert into likes(email, entry_id, day) values (v_email, p_entry, v_day);
  update entries set vote_count = vote_count + 1 where entry_id = p_entry;
  return 'ok';
end $$;

create or replace function my_likes_today()
returns table(entry_id text) language sql security definer set search_path = public as $$
  select l.entry_id from likes l
  where l.email = voter_email()
    and l.day = (now() at time zone 'Asia/Singapore')::date;
$$;

-- Only signed-in voters may call the functions
revoke execute on function register_voter(text, boolean), cast_like(text), my_likes_today() from public, anon;
grant  execute on function register_voter(text, boolean), cast_like(text), my_likes_today() to authenticated;
grant  execute on function voter_email() to anon, authenticated;

-- ── Seed: all 146 entries (student_name / category are informational; the page reads its own list) ──
insert into entries (entry_id, student_name, category) values
  ('D01', 'Noah', 'drum_tbc'),
  ('D02', 'Brandon Chay', 'drum_tbc'),
  ('D03', 'Dr. Henry', 'drum_tbc'),
  ('D04', 'Wang Ying Han', 'drum_tbc'),
  ('D05', 'Oscar Nilsson', 'drum_tbc'),
  ('D06', 'Teng Yu Kang', 'drum_tbc'),
  ('D07', 'Nathaniel Cheng', 'drum_tbc'),
  ('D08', 'Vinoshini', 'drum_tbc'),
  ('D09', 'Reeann', 'drum_tbc'),
  ('D10', 'Ian Zhang Xufan', 'drum_tbc'),
  ('D11', 'Shengkai', 'drum_tbc'),
  ('D12', 'Minn Moe Thauk', 'drum_tbc'),
  ('D13', 'George Ma', 'drum_tbc'),
  ('D14', 'Wu XiaoKai', 'drum_tbc'),
  ('D15', 'Rayjun', 'drum_tbc'),
  ('D16', 'Kerwin', 'drum_tbc'),
  ('D17', 'Yu En', 'drum_tbc'),
  ('D18', 'Jotham Wong', 'drum_tbc'),
  ('D19', 'Solomon', 'drum_tbc'),
  ('D20', 'Roy Wang', 'drum_tbc'),
  ('D21', 'Jasper', 'drum_tbc'),
  ('D22', 'Alex', 'drum_tbc'),
  ('D23', 'Aaron Moulik', 'drum_tbc'),
  ('D24', 'Xi Zhe', 'drum_tbc'),
  ('D25', 'Terrence Kuo', 'drum_tbc'),
  ('D26', 'Enzo', 'drum_tbc'),
  ('D27', 'Nathan', 'drum_tbc'),
  ('D28', 'Owen', 'drum_tbc'),
  ('D29', 'Reilly', 'drum_tbc'),
  ('D30', 'Kang De', 'drum_tbc'),
  ('D31', 'Xavier Ho', 'drum_tbc'),
  ('D32', 'Evan Ho', 'drum_tbc'),
  ('D33', 'Lucas Tay', 'drum_tbc'),
  ('D34', 'Song Ji', 'drum_tbc'),
  ('D35', 'Hogan Seow', 'drum_tbc'),
  ('D36', 'Kalyani', 'drum_tbc'),
  ('D37', 'Jorge', 'drum_tbc'),
  ('D38', 'Jeremiah Eng', 'drum_tbc'),
  ('D39', 'Clement', 'drum_tbc'),
  ('D40', 'Kshriya', 'drum_tbc'),
  ('D41', 'Evan Loh', 'drum_tbc'),
  ('D42', 'Edin Reza', 'drum_tbc'),
  ('D43', 'Rushvin', 'drum_tbc'),
  ('D44', 'Ler Yee', 'drum_tbc'),
  ('D45', 'Kiefer', 'drum_tbc'),
  ('P01', 'Raphael Nah', 'piano_tbc'),
  ('P02', 'Yi Kai', 'piano_tbc'),
  ('P03', 'Naila', 'piano_tbc'),
  ('P04', 'Yi Ze', 'piano_tbc'),
  ('P05', 'Colin Koh', 'piano_tbc'),
  ('P06', 'Naura', 'piano_tbc'),
  ('P07', 'Hannah Thian', 'piano_tbc'),
  ('P08', 'Shuo Heng', 'piano_tbc'),
  ('P09', 'Ella Lim', 'piano_tbc'),
  ('P10', 'Katrielle Wong', 'piano_tbc'),
  ('P11', 'Martin Ho', 'piano_tbc'),
  ('P12', 'Haley Lim', 'piano_tbc'),
  ('P13', 'Ayda Soo', 'piano_tbc'),
  ('P14', 'En Ting', 'piano_tbc'),
  ('P15', 'Chang Ze', 'piano_tbc'),
  ('P16', 'Yu Xuan', 'piano_tbc'),
  ('P17', 'Jayden Lam', 'piano_tbc'),
  ('P18', 'Lim Jun De', 'piano_tbc'),
  ('P19', 'Chamuel Nah', 'piano_tbc'),
  ('P20', 'Isabel Liew', 'piano_tbc'),
  ('P21', 'Bang Zheng', 'piano_tbc'),
  ('P22', 'Aurora', 'piano_tbc'),
  ('P23', 'Jasper Siew', 'piano_tbc'),
  ('P24', 'Ya Wen', 'piano_tbc'),
  ('P25', 'Jolene Xu', 'piano_tbc'),
  ('P26', 'Chloe Yee', 'piano_tbc'),
  ('P27', 'Kyriella Lee', 'piano_tbc'),
  ('P28', 'Orlando', 'piano_tbc'),
  ('P29', 'Hou Yu', 'piano_tbc'),
  ('P30', 'Camby', 'piano_tbc'),
  ('P31', 'Angela', 'piano_tbc'),
  ('P32', 'Parris', 'piano_tbc'),
  ('P33', 'Aelia', 'piano_tbc'),
  ('P34', 'Katrina', 'piano_tbc'),
  ('P35', 'Sarah', 'piano_tbc'),
  ('P36', 'Marverick', 'piano_tbc'),
  ('P37', 'Leo', 'piano_tbc'),
  ('P38', 'Emery', 'piano_tbc'),
  ('P39', 'Vienna', 'piano_tbc'),
  ('P40', 'Cheng Feng', 'piano_tbc'),
  ('P41', 'Yike', 'piano_tbc'),
  ('P42', 'Evan', 'piano_tbc'),
  ('P43', 'Coco', 'piano_tbc'),
  ('P44', 'Ruoning', 'piano_tbc'),
  ('P45', 'Valencia', 'piano_tbc'),
  ('P46', 'Tian Mei', 'piano_tbc'),
  ('P47', 'Elon', 'piano_tbc'),
  ('P48', 'Xuan He', 'piano_tbc'),
  ('P49', 'Hannalyn', 'piano_tbc'),
  ('P50', 'Gekki', 'piano_tbc'),
  ('P51', 'Ensley', 'piano_tbc'),
  ('P52', 'Luke', 'piano_tbc'),
  ('P53', 'Ethan', 'piano_tbc'),
  ('P54', 'Judy', 'piano_tbc'),
  ('P55', 'Clyden Goh', 'piano_tbc'),
  ('P56', 'Wong Wan Xin', 'piano_tbc'),
  ('P57', 'Phoebe Hiew', 'piano_tbc'),
  ('P58', 'Yenjay Goh', 'piano_tbc'),
  ('P59', 'TBC', 'piano_tbc'),
  ('P60', 'TBC', 'piano_tbc'),
  ('P61', 'TBC', 'piano_tbc'),
  ('P62', 'TBC', 'piano_tbc'),
  ('P63', 'TBC', 'piano_tbc'),
  ('P64', 'TBC', 'piano_tbc'),
  ('P65', 'TBC', 'piano_tbc'),
  ('P66', 'TBC', 'piano_tbc'),
  ('P67', 'TBC', 'piano_tbc'),
  ('P68', 'TBC', 'piano_tbc'),
  ('P69', 'TBC', 'piano_tbc'),
  ('P70', 'TBC', 'piano_tbc'),
  ('P71', 'TBC', 'piano_tbc'),
  ('P72', 'TBC', 'piano_tbc'),
  ('P73', 'TBC', 'piano_tbc'),
  ('P74', 'TBC', 'piano_tbc'),
  ('P75', 'TBC', 'piano_tbc'),
  ('P76', 'TBC', 'piano_tbc'),
  ('P77', 'TBC', 'piano_tbc'),
  ('P78', 'TBC', 'piano_tbc'),
  ('P79', 'TBC', 'piano_tbc'),
  ('P80', 'TBC', 'piano_tbc'),
  ('P81', 'TBC', 'piano_tbc'),
  ('P82', 'TBC', 'piano_tbc'),
  ('P83', 'TBC', 'piano_tbc'),
  ('P84', 'TBC', 'piano_tbc'),
  ('P85', 'TBC', 'piano_tbc'),
  ('P86', 'TBC', 'piano_tbc'),
  ('P87', 'TBC', 'piano_tbc'),
  ('P88', 'TBC', 'piano_tbc'),
  ('P89', 'TBC', 'piano_tbc'),
  ('P90', 'TBC', 'piano_tbc'),
  ('P91', 'TBC', 'piano_tbc'),
  ('P92', 'TBC', 'piano_tbc'),
  ('P93', 'TBC', 'piano_tbc'),
  ('P94', 'TBC', 'piano_tbc'),
  ('P95', 'TBC', 'piano_tbc'),
  ('P96', 'TBC', 'piano_tbc'),
  ('P97', 'TBC', 'piano_tbc'),
  ('P98', 'TBC', 'piano_tbc'),
  ('P99', 'Ming Jun', 'piano_young'),
  ('P100', 'Ming Xiu', 'piano_young'),
  ('P101', 'Ellie Ong', 'piano_young')
on conflict (entry_id) do nothing;

-- ── Handy checks ──
-- select count(*) from entries;                                   -- expect 146
-- select entry_id, student_name, vote_count from entries order by vote_count desc limit 20;
-- Lead list for the results email:
-- select distinct email, name from voters where opt_in = true order by email;
