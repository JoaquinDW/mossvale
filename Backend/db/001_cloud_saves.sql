-- One cloud copy of the farm per signed-in player (Neon Auth user id).
-- `data` is the exact JSON the app writes locally, kept as text so it round-trips byte for byte.
create table if not exists cloud_saves (
  user_id       text primary key,
  player_id     text not null,
  total_actions integer not null default 0 check (total_actions >= 0),
  saved_at      timestamptz not null,
  app_version   text,
  data          text not null check (octet_length(data) <= 2000000),
  updated_at    timestamptz not null default now()
);
