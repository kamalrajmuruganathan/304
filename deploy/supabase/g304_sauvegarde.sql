-- ============================================================================
-- 304 : sauvegarde de la progression (statistiques, succès, historique,
-- préférences) liée au joueur du classement. Récupération sur un autre
-- téléphone avec le code ami + une clé de 8 caractères (montrée au joueur).
-- Aucune lecture directe : fonctions security definer seulement.
-- ============================================================================
alter table g304_joueurs add column if not exists cle text;

create table if not exists g304_sauvegarde (
  joueur uuid primary key references g304_joueurs(id) on delete cascade,
  donnees jsonb not null,
  maj timestamptz not null default now()
);
create table if not exists g304_essais (
  code text not null,
  quand timestamptz not null default now()
);
create index if not exists g304_essais_code on g304_essais (code, quand);
alter table g304_sauvegarde enable row level security;
alter table g304_essais enable row level security;
revoke all on g304_sauvegarde, g304_essais from anon, authenticated;

-- enregistre la sauvegarde (64 Ko au plus) ; renvoie le code ami et la clé
create or replace function g304_sauver(p_joueur uuid, p_secret uuid, p_donnees jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v g304_joueurs%rowtype;
  a text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  k text;
begin
  v := g304_moi(p_joueur, p_secret);
  if p_donnees is null or jsonb_typeof(p_donnees) <> 'object'
     or octet_length(p_donnees::text) > 65536 then
    raise exception 'g304:taille';
  end if;
  k := v.cle;
  if k is null then
    k := '';
    for i in 1..8 loop
      k := k || substr(a, 1 + floor(random() * length(a))::int, 1);
    end loop;
    update g304_joueurs set cle = k where id = p_joueur;
  end if;
  insert into g304_sauvegarde (joueur, donnees, maj) values (p_joueur, p_donnees, now())
  on conflict (joueur) do update set donnees = excluded.donnees, maj = now();
  return jsonb_build_object('code', v.code_ami, 'cle', k);
end $$;

-- récupère la sauvegarde (et l'identité) avec le code ami + la clé ;
-- 10 essais par heure et par code au plus. Les refus sont renvoyés dans la
-- réponse ({"erreur": …}) et non levés : une exception annulerait aussi
-- l'enregistrement de l'essai, et la limite ne compterait rien.
create or replace function g304_restaurer(p_code text, p_cle text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  c text := upper(btrim(coalesce(p_code, '')));
  k text := upper(replace(replace(btrim(coalesce(p_cle, '')), '-', ''), ' ', ''));
  v g304_joueurs%rowtype;
  d jsonb;
begin
  delete from g304_essais where quand < now() - interval '1 day';
  if (select count(*) from g304_essais where code = c and quand > now() - interval '1 hour') >= 10 then
    return jsonb_build_object('erreur', 'trop');
  end if;
  insert into g304_essais (code) values (c);
  select * into v from g304_joueurs where code_ami = c and cle is not null and cle = k;
  if not found then return jsonb_build_object('erreur', 'cle'); end if;
  select donnees into d from g304_sauvegarde where joueur = v.id;
  if d is null then return jsonb_build_object('erreur', 'vide'); end if;
  update g304_joueurs set vu_le = now() where id = v.id;
  return jsonb_build_object('id', v.id, 'secret', v.secret, 'code', v.code_ami,
    'cle', v.cle, 'donnees', d);
end $$;

revoke all on function g304_sauver(uuid, uuid, jsonb), g304_restaurer(text, text) from public;
grant execute on function g304_sauver(uuid, uuid, jsonb), g304_restaurer(text, text) to anon, authenticated;
