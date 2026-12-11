-- ============================================================================
-- 304 : avis des joueurs (bouton « Donner mon avis » de l'accueil).
-- Écriture seule par la fonction g304_envoyer_avis ; lecture par Kamal
-- (Supabase → Table editor → g304_avis). Aucune donnée d'identification :
-- note, texte, langue, version et plateforme seulement.
-- ============================================================================
create table if not exists g304_avis (
  id bigserial primary key,
  cree_le timestamptz not null default now(),
  note int check (note between 1 and 5),
  texte text not null default '',
  langue text not null default '',
  version text not null default '',
  plateforme text not null default '',
  traite boolean not null default false
);
alter table g304_avis enable row level security;
revoke all on g304_avis from anon, authenticated;
revoke all on sequence g304_avis_id_seq from anon, authenticated;

create or replace function g304_envoyer_avis(p_note int, p_texte text, p_langue text,
  p_version text, p_plateforme text)
returns void language plpgsql security definer set search_path = public as $$
declare t text := left(btrim(coalesce(p_texte, '')), 1000);
begin
  if (p_note is null or p_note not between 1 and 5) and t = '' then
    raise exception 'g304:vide';
  end if;
  -- garde-fou contre l'envoi en rafale (appli détournée)
  if (select count(*) from g304_avis where cree_le > now() - interval '1 minute') >= 30 then
    raise exception 'g304:trop';
  end if;
  insert into g304_avis (note, texte, langue, version, plateforme)
  values (case when p_note between 1 and 5 then p_note end, t,
    left(coalesce(p_langue, ''), 5), left(coalesce(p_version, ''), 20),
    left(coalesce(p_plateforme, ''), 20));
end $$;
revoke all on function g304_envoyer_avis(int, text, text, text, text) from public;
grant execute on function g304_envoyer_avis(int, text, text, text, text) to anon, authenticated;
