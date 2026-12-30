# Supabase ja valmennus

Nykyinen ympäristö säilyttää projektin, Auth-tunnukset ja valmennuksen tiedot. Älä suorita pohjaskeemaa tai käyttäjien alustusta uudelleen tuotannossa. Tarkista sovelletut migraatiot ennen päivitystä.

## Asennus vain uuteen testiympäristöön

1. Aja `supabase.sql`, `supabase/admin-invitations.sql`, `supabase/client-portal.sql` ja `supabase/coaching.sql`. Aja `supabase/migrations/20261229130936_coach_aliases.sql`. Älä anna selaimelle pääsyä tähän välivaiheeseen.
2. Luo valmentajien vahvistetut Auth-tilit ja lisää niiden UUID:t `pt_data.admins`-tauluun. Lisää käyttäjänimien pienaakkosmuodot ja samoja tilejä vastaavat UUID:t tauluun `public.pt_coach_aliases`. Varmista, että sähköpostiosoite on omistajan käytössä. Ota Authin TOTP käyttöön.
3. Aja `secure_coaching` ja `auth_registration_transaction` järjestyksessä, kumpikin yhtenä tapahtumana. Vanhat avoimet ohjelmakutsut lakkaavat antamasta pääsyä. Julkinen käyttäjä luodaan tämän jälkeen `pt-register`-palvelulla, asiakas- ja valmentajakutsut `pt-admin-setup`-palvelulla. Suora rekisteröityminen Authin kautta ilman palvelun valtuutusta on estetty. Tietokannan omien Auth-triggerien toimivuus on tarkistettava myös Auth-päivitysten jälkeen.
4. Muokkaa vain `valmennus/index.html`-sivun `cloud-config`-osion julkista projektiosoitetta ja julkaistavaa avainta sekä CSP:n `connect-src`-arvoa. Salaisia avaimia ei laiteta GitHubiin, Netlifyyn tai selaimeen.
5. Julkaise `pt-admin-setup`, `pt-register` ja `pt-coach-login` yhteisen `_shared/site.ts`-tiedoston kanssa. Ne käsittelevät kirjautumattoman käyttäjän pyyntöjä. Ne tarkastavat alkuperän ja kutsun, salasanan tai käyttäjän syötteen itse. Supabase CLI:n `functions deploy` -komennon valinta on `--no-verify-jwt` vain näille kolmelle palvelulle.
6. Selainpyynnöissä sallitaan vain `https://strengthbyelias.netlify.app`. Vaihda arvoa tarvittaessa asettamalla `SBE_SITE_ORIGIN` vahvistettuun HTTPS-alkuperään ilman loppuviivaa, polkua tai jokerimerkkejä. Julkaise kaikki kolme funktiota yhdessä, jos muutat yhteistä oletusarvoa. Tarkista toiminta julkaisun jälkeen komennolla `python3 tests/origins.py`. Testi tekee vain OPTIONS-pyyntöjä eikä käytä käyttäjätunnuksia.
   - Vahvista sähköpostipalautuksen osoite erikseen Supabasen kohdassa Authentication → URL Configuration. Aseta Site URL -kenttään ja Redirect URLs -listaan `https://strengthbyelias.netlify.app/valmennus/`. Testaa palautus omalla vahvistetulla sähköpostitilillä. Tarkista myös viestin toimitus ja lopullinen osoite.
   - Käyttäjänimellä kirjautuminen käyttää `pt-coach-login`-funktiota, rekisteröityminen ja palautusavain `pt-register`-funktiota ja kutsun käyttöönotto `pt-admin-setup`-funktiota. Pelkkä Auth-asetusten onnistunut lataus ei varmista näiden toimintaa.
7. Kokeile ilmoittautumista erillisellä nimimerkillä. Tarkista palautusavaimen vaihto sekä vanhan avaimen kertakäyttöisyys. Jos käyttäjä valitsee kutsun liittämisen, hänet yhdistetään kutsun asiakaskorttiin vasta kirjautumisen ja vahvistuksen jälkeen.

## Tietojen rajaus

- Käyttäjänimitili käyttää Supabase Authissa sisäistä osoitetta varatusta `.invalid`-nimiavaruudesta. Siihen ei lähetetä viestejä. Suojaa palautusavain ja pidä se poissa lokeista. Salasanan palautuksen yhteydessä vanha avain vaihtuu uuteen.
- Molemmat valmentajat näkevät ja hoitavat yhteistä työtilaa. Vain kutsun luonut valmentaja ja kyseinen asiakas voivat käyttää keskustelua. Molempien valmentajien tulee suojata omat tilinsä omalla tunnistussovelluksellaan ja vaihtaa aloitussalasana. Valmentajatunnusta ei voi luoda julkisesti.
- Ohjelmamerkinnät kulkevat kirjautuneen käyttäjän palvelun kautta. Palvelin käyttää aiempaa lokitaulua. URL-osoite tai pelkkä ohjelman tunniste ei anna tietokantaan pääsyä.
- Asiakaskortin nimenomainen poisto tarkastaa työtilan version. Se poistaa kutsusta luodun asiakastilin ja siihen liittyvät valmennustiedot. Erillinen käyttäjänimellä luotu tili ja henkilökohtainen päiväkirja säilyvät. Varmuuskopion tuonti ei voi poistaa kortteja hiljaisesti.
- Ohjelman tai paikallisen kokeilun tuonti ja vienti sisältää yksityistä tietoa. Pidä omat varmuuskopiot suojattuina ja huolehdi niiden poistosta. Rajaa myös pääsy Supabasen hallintapaneeliin. Sovelluksen käyttöoikeudet ja ylläpitotilin oikeudet ovat eri asioita.
