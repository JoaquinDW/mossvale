-- Players who get the in-app developer tools (free gems, Pro preview) in any build.
-- Add one with: insert into admins (user_id, note) values ('<neon_auth user id>', 'who');
create table if not exists admins (
  user_id    text primary key,
  note       text,
  created_at timestamptz not null default now()
);
