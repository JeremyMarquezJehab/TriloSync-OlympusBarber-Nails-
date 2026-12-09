-- Pega todo esto en Supabase > SQL Editor > New query > Run

-- 1) Tabla de perfiles (la clave y el correo los guarda Supabase Auth, cifrados)
create table public.perfiles (
  id uuid primary key references auth.users(id) on delete cascade,
  usuario text not null unique check (usuario ~ '^[a-z0-9._]{4,20}$'),
  notificaciones boolean not null default true,
  creado_en timestamptz not null default now()
);

-- 2) Seguridad: cada persona solo puede ver su propio perfil
alter table public.perfiles enable row level security;
create policy "ver mi perfil" on public.perfiles
  for select using (auth.uid() = id);

-- 3) Crea el perfil automáticamente al registrarse
create function public.crear_perfil() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.perfiles (id, usuario, notificaciones)
  values (
    new.id,
    lower(new.raw_user_meta_data->>'usuario'),
    coalesce((new.raw_user_meta_data->>'notificaciones')::boolean, true)
  );
  return new;
end $$;

create trigger al_crear_usuario
  after insert on auth.users
  for each row execute function public.crear_perfil();

-- 4) Permite comprobar si un usuario está libre (sin exponer la tabla)
create function public.usuario_disponible(nombre text) returns boolean
language sql security definer set search_path = public as $$
  select not exists (select 1 from public.perfiles where usuario = lower(nombre));
$$;
grant execute on function public.usuario_disponible(text) to anon, authenticated;

-- 5) Permite que cada persona lea su propio perfil al iniciar sesión
grant select on public.perfiles to authenticated;
