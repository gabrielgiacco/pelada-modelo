-- Rodar UMA vez no Supabase (projeto pelada-modelo): SQL Editor → New query → colar tudo → Run
create extension if not exists pgcrypto with schema extensions;

create table public.licencas (
  codigo text primary key,
  cliente text not null default '',
  contato text not null default '',
  obs text not null default '',
  pago_ate date not null,
  bloqueado boolean not null default false,
  criado_em timestamptz not null default now(),
  ultimo_acesso timestamptz
);

create table public.peladas (
  id uuid primary key default gen_random_uuid(),
  codigo text not null unique references public.licencas(codigo) on update cascade on delete cascade,
  chave_editar text not null default encode(extensions.gen_random_bytes(12), 'hex'),
  chave_ver text not null default encode(extensions.gen_random_bytes(12), 'hex'),
  estado jsonb,
  config jsonb,
  historico jsonb,
  atualizado_em timestamptz not null default now()
);

create table public.admin_config (
  id int primary key default 1 check (id = 1),
  senha_hash text not null
);
insert into public.admin_config (senha_hash) values ('7288eef137c691d11f29c2d80954770580f70a04ef9522d2e0f15beb7a5e8022');

-- Ninguém acessa as tabelas direto: só pelas funções abaixo
alter table public.licencas enable row level security;
alter table public.peladas enable row level security;
alter table public.admin_config enable row level security;

create or replace function public.status_licenca(p_bloqueado boolean, p_pago_ate date)
returns text language sql stable set search_path = '' as $$
  select case when p_bloqueado then 'bloqueado'
              when p_pago_ate < (now() at time zone 'America/Sao_Paulo')::date then 'vencido'
              else 'ok' end
$$;

-- Dono abre o app com o código de ativação
create or replace function public.abrir_pelada(p_codigo text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare l licencas; p peladas; st text;
begin
  select * into l from licencas where codigo = upper(trim(p_codigo));
  if not found then return jsonb_build_object('status', 'invalido'); end if;
  update licencas set ultimo_acesso = now() where codigo = l.codigo;
  st := status_licenca(l.bloqueado, l.pago_ate);
  if st <> 'ok' then return jsonb_build_object('status', st, 'pago_ate', l.pago_ate); end if;
  select * into p from peladas where codigo = l.codigo;
  if not found then insert into peladas (codigo) values (l.codigo) returning * into p; end if;
  return jsonb_build_object('status', 'ok', 'pago_ate', l.pago_ate, 'id', p.id,
    'chave', p.chave_editar, 'chave_ver', p.chave_ver,
    'estado', p.estado, 'config', p.config, 'historico', p.historico);
end $$;

-- Quem tem o link (acompanhar ou organizar) lê a pelada
create or replace function public.ler_pelada(p_id uuid, p_chave text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare p peladas; l licencas; papel text; st text;
begin
  select * into p from peladas where id = p_id;
  if not found then return jsonb_build_object('status', 'invalido'); end if;
  papel := case when p_chave = p.chave_editar then 'editar' when p_chave = p.chave_ver then 'ver' end;
  if papel is null then return jsonb_build_object('status', 'invalido'); end if;
  select * into l from licencas where codigo = p.codigo;
  st := status_licenca(l.bloqueado, l.pago_ate);
  if st <> 'ok' then return jsonb_build_object('status', st); end if;
  return jsonb_build_object('status', 'ok', 'papel', papel, 'pago_ate', l.pago_ate, 'id', p.id,
    'chave_ver', p.chave_ver, 'estado', p.estado, 'config', p.config, 'historico', p.historico);
end $$;

-- Salva (só com a chave de organizar). Campo nulo = não muda.
create or replace function public.salvar_pelada(p_id uuid, p_chave text,
  p_estado jsonb default null, p_config jsonb default null, p_historico jsonb default null)
returns text language plpgsql security definer set search_path = public, extensions as $$
declare p peladas; l licencas; st text;
begin
  select * into p from peladas where id = p_id and chave_editar = p_chave;
  if not found then return 'invalido'; end if;
  select * into l from licencas where codigo = p.codigo;
  st := status_licenca(l.bloqueado, l.pago_ate);
  if st <> 'ok' then return st; end if;
  update peladas set estado = coalesce(p_estado, estado), config = coalesce(p_config, config),
    historico = coalesce(p_historico, historico), atualizado_em = now() where id = p_id;
  return 'ok';
end $$;

-- ===== Painel do dono do app (protegido por senha) =====
create or replace function public.admin_ok(p_senha text)
returns boolean language sql security definer set search_path = public, extensions as $$
  select exists (select 1 from admin_config where senha_hash = encode(digest(coalesce(p_senha, ''), 'sha256'), 'hex'))
$$;
revoke execute on function public.admin_ok(text) from public, anon, authenticated;

create or replace function public.admin_listar(p_senha text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
begin
  if not admin_ok(p_senha) then raise exception 'senha invalida'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'codigo', l.codigo, 'cliente', l.cliente, 'contato', l.contato, 'obs', l.obs,
      'pago_ate', l.pago_ate, 'bloqueado', l.bloqueado, 'status', status_licenca(l.bloqueado, l.pago_ate),
      'criado_em', l.criado_em, 'ultimo_acesso', l.ultimo_acesso,
      'nome_pelada', p.config ->> 'nome') order by l.pago_ate)
    from licencas l left join peladas p on p.codigo = l.codigo), '[]'::jsonb);
end $$;

create or replace function public.admin_criar(p_senha text, p_cliente text, p_contato text, p_dias int)
returns text language plpgsql security definer set search_path = public, extensions as $$
declare letras text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; cod text; b bytea; i int;
begin
  if not admin_ok(p_senha) then raise exception 'senha invalida'; end if;
  loop
    b := gen_random_bytes(8); cod := 'PELADA-';
    for i in 0..7 loop
      if i = 4 then cod := cod || '-'; end if;
      cod := cod || substr(letras, (get_byte(b, i) % 32) + 1, 1);
    end loop;
    exit when not exists (select 1 from licencas where codigo = cod);
  end loop;
  insert into licencas (codigo, cliente, contato, pago_ate)
    values (cod, coalesce(p_cliente, ''), coalesce(p_contato, ''), (now() at time zone 'America/Sao_Paulo')::date + greatest(p_dias, 0));
  return cod;
end $$;

create or replace function public.admin_renovar(p_senha text, p_codigo text, p_meses int)
returns date language plpgsql security definer set search_path = public, extensions as $$
declare d date;
begin
  if not admin_ok(p_senha) then raise exception 'senha invalida'; end if;
  update licencas set pago_ate = (greatest(pago_ate, (now() at time zone 'America/Sao_Paulo')::date) + make_interval(months => p_meses))::date
    where codigo = p_codigo returning pago_ate into d;
  return d;
end $$;

create or replace function public.admin_bloquear(p_senha text, p_codigo text, p_bloquear boolean)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if not admin_ok(p_senha) then raise exception 'senha invalida'; end if;
  update licencas set bloqueado = p_bloquear where codigo = p_codigo;
end $$;

create or replace function public.admin_editar(p_senha text, p_codigo text, p_cliente text, p_contato text, p_obs text, p_pago_ate date)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if not admin_ok(p_senha) then raise exception 'senha invalida'; end if;
  update licencas set cliente = coalesce(p_cliente, cliente), contato = coalesce(p_contato, contato),
    obs = coalesce(p_obs, obs), pago_ate = coalesce(p_pago_ate, pago_ate) where codigo = p_codigo;
end $$;

create or replace function public.admin_excluir(p_senha text, p_codigo text)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if not admin_ok(p_senha) then raise exception 'senha invalida'; end if;
  delete from licencas where codigo = p_codigo;
end $$;

create or replace function public.admin_trocar_senha(p_senha text, p_nova text)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if not admin_ok(p_senha) then raise exception 'senha invalida'; end if;
  if length(coalesce(p_nova, '')) < 8 then raise exception 'senha curta'; end if;
  update admin_config set senha_hash = encode(digest(p_nova, 'sha256'), 'hex') where id = 1;
end $$;
