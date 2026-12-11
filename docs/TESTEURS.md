# Kit pour les testeurs (test fermé Google Play)

Google exige, pour un nouveau compte personnel, un **test fermé d'au moins 12 testeurs
pendant 14 jours d'affilée** avant la publication (voir `PLAY_CONSOLE.md` §7).
Ce fichier contient tout ce qu'il faut envoyer aux testeurs.

## 1. Ce que fait Kamal (une fois)

1. Play Console → **Tester → Tests fermés** → créer le canal et la liste de testeurs
   (adresses Gmail des 12 personnes au moins ; en prévoir 15 à 20, certains oublient).
2. Téléverser le `.aab` (release GitHub `android-N`, fichier `304.aab`).
3. Copier le **lien d'inscription** affiché par la console (« Rejoindre sur le Web »).
4. Envoyer le message ci-dessous (WhatsApp, e-mail) en remplaçant `[LIEN]`.
5. Pendant les 14 jours : lire les avis (Supabase → Table editor → `g304_avis`, ou demander à
   Claude de les lire) et publier les corrections (chaque fusion sur `main` = nouveau `.aab`).

Important pour Google : les testeurs doivent **garder l'appli installée 14 jours** et
**l'ouvrir de temps en temps**. Google demande ensuite ce qui a été testé et changé : noter
les retours reçus et les corrections faites.

## 2. Ce que fait chaque testeur

1. Ouvrir le lien d'inscription **avec le compte Gmail donné à Kamal**, toucher « Devenir testeur ».
2. Installer **304** depuis le Play Store (le lien de la page d'inscription y mène).
3. Jouer quelques minutes, plusieurs jours sur les 14 : partie rapide, donne du jour, tournoi,
   une table avec un ami.
4. Donner son avis dans l'appli : accueil → **Donner mon avis** (note + quelques mots, sans nom).
5. **Ne pas désinstaller** avant la fin des 14 jours.

## 3. Messages prêts à envoyer

### Français
> Bonjour ! Je publie **304**, le jeu de cartes de Jaffna, sur le Play Store. Google me demande
> 12 testeurs pendant 14 jours : tu veux bien m'aider ? 🙏
> 1. Ouvre ce lien avec ton compte Gmail : [LIEN] et touche « Devenir testeur ».
> 2. Installe 304 depuis le Play Store.
> 3. Joue de temps en temps pendant 14 jours et **garde l'appli installée**.
> 4. Dis-moi ce que tu en penses avec le bouton « Donner mon avis » de l'accueil.
> C'est gratuit, sans publicité et sans argent réel. Merci !

### English
> Hi! I'm publishing **304**, the Jaffna card game, on the Play Store. Google asks me for
> 12 testers for 14 days — could you help? 🙏
> 1. Open this link with your Gmail account: [LINK] and tap "Become a tester".
> 2. Install 304 from the Play Store.
> 3. Play from time to time for 14 days and **keep the app installed**.
> 4. Tell me what you think with the "Give feedback" button on the home screen.
> It's free, with no ads and no real money. Thank you!

### தமிழ்
> வணக்கம்! யாழ்ப்பாணத்தின் **304** சீட்டாட்டத்தை Play Store-இல் வெளியிடுகிறேன். Google-க்கு
> 14 நாட்களுக்கு 12 சோதனையாளர்கள் தேவை — உதவ முடியுமா? 🙏
> 1. உங்கள் Gmail கணக்குடன் இந்த இணைப்பைத் திறந்து [LINK] « சோதனையாளராகுங்கள் » என்பதைத் தொடுங்கள்.
> 2. Play Store-இலிருந்து 304-ஐ நிறுவுங்கள்.
> 3. 14 நாட்கள் அவ்வப்போது விளையாடுங்கள், **செயலியை நீக்க வேண்டாம்**.
> 4. முகப்புத் திரையில் உள்ள « கருத்து தெரிவிக்க » பொத்தான் மூலம் உங்கள் கருத்தைச் சொல்லுங்கள்.
> இது இலவசம், விளம்பரம் இல்லை, உண்மையான பணம் இல்லை. நன்றி!

### සිංහල
> ආයුබෝවන්! මම යාපනයේ **304** කාඩ් ක්‍රීඩාව Play Store හි පළ කරනවා. Google ට දින 14 ක්
> පරීක්ෂකයින් 12 දෙනෙක් අවශ්‍යයි — උදව් කරන්න පුළුවන්ද? 🙏
> 1. ඔබේ Gmail ගිණුමෙන් මෙම සබැඳිය විවෘත කර [LINK] « පරීක්ෂකයෙකු වන්න » ස්පර්ශ කරන්න.
> 2. Play Store වෙතින් 304 ස්ථාපනය කරන්න.
> 3. දින 14 ක් වරින් වර ක්‍රීඩා කරන්න, **යෙදුම ඉවත් නොකරන්න**.
> 4. මුල් තිරයේ « අදහස් දෙන්න » බොත්තමෙන් ඔබේ අදහස කියන්න.
> එය නොමිලේ, දැන්වීම් නැත, සැබෑ මුදල් නැත. ස්තූතියි!

(Textes tamoul et cingalais traduits par Claude : à faire relire, voir `docs/relecture/`.
Sur le Play Store en anglais, le bouton s'appelle « Become a tester » ; s'il est traduit sur le
téléphone du testeur, le libellé peut différer.)

## 4. En attendant le Play Store

Sans attendre le compte Google Play, on peut déjà faire essayer :
- **Version web** (sans installation) : https://kamalrajmuruganathan.github.io/304/app/
- **APK Android** (installation manuelle, autoriser « sources inconnues ») :
  https://github.com/kamalrajmuruganathan/304/releases/latest/download/304.apk
