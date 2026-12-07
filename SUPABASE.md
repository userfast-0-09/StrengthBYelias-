# Yhteinen työtila

Strenghtbyeliasin julkaistu sivu käyttää Supabase-työtilaa. Käyttöönotossa ylläpitäjä avaa hänelle osoitetun kertakäyttöisen linkin ja valitsee salasanansa. Sen jälkeen hän kirjautuu omalla sähköpostiosoitteellaan ja salasanallaan.

Sovellus toimii ilman taustapalvelua. Tällöin valmentajan tiedot ovat selaimessa ja asiakkaat voivat avata ohjelman linkistä. Asiakas lähettää treenimerkinnät valmentajalle tiedostona.

## Ota yhteinen työtila käyttöön uudessa projektissa

1. Luo Supabase-projekti. Suorita tiedosto `supabase.sql` projektin SQL Editorissa.
2. Luo kummallekin ylläpitäjälle oma vahvistettu sähköposti- ja salasanatunnus kohdassa **Authentication → Users**. Julkista rekisteröitymistä ei tarvita.
3. Lisää juuri luotujen tunnusten käyttäjätunnisteet ylläpitäjiksi SQL Editorissa. Korvaa arvot kahden oikean tilin UUID-tunnisteilla.

   ```sql
   insert into pt_data.admins (user_id)
   values ('ENSIMMÄINEN-KÄYTTÄJÄTUNNISTE'), ('TOINEN-KÄYTTÄJÄTUNNISTE')
   on conflict do nothing;
   ```

4. Aseta `index.html`-tiedoston `cloud-config`-lohkoon projektin HTTPS-osoite ja sen **publishable**-avain.

   ```html
   <script id="cloud-config" type="application/json">
   {"url":"https://PROJECT.supabase.co","publishableKey":"sb_publishable_..."}
   </script>
   ```

   Palvelinavaimet ja salasanat säilytetään julkaisun ulkopuolella.

5. Kirjaudu julkaistuun sovellukseen. Jos yhteinen työtila on tyhjä, voit tuoda aiemmat tiedot kohdasta **Varmuuskopio → Tuo tämän selaimen tiedot**. Voit myös tuoda varmuuskopiotiedoston, jolloin tiedosto korvaa yhteisen työtilan asiakas- ja ohjelmatiedot. Kirjautumissivun linkistä pääset edelleen selaimen omaan työtilaan.

Kun yhteinen työtila on käytössä, ylläpitäjät pääsevät samoihin tietoihin omilla tunnuksillaan. Asiakas voi avata aktiivisen ohjelman hänelle jaetusta ohjelmalinkistä. Treenimerkinnät näkyvät ylläpitäjille päivityksen jälkeen. Kun asiakkaalle annetaan uusi ohjelma, aiemman ohjelman linkki lakkaa toimimasta. Jaa uusi linkki asiakaskortista.

## Asiakastilit ja viestit

1. Käytössä olevaan projektiin riittää, että suoritat `supabase/client-portal.sql`-tiedoston SQL Editorissa. Uudessa projektissa suorita ensin `supabase.sql`. Jos otat käyttöön myös ylläpitäjien kertakäyttöiset kutsut uudessa projektissa, suorita lisäksi `supabase/admin-invitations.sql`.
2. Julkaise päivitetty `pt-admin-setup`-Edge Function samassa Supabase-projektissa komennolla `supabase functions deploy pt-admin-setup --project-ref PROJEKTIN_TUNNISTE --no-verify-jwt`. Kutsun saaja käyttää toimintoa ennen kirjautumista. Funktio varmistaa käyttöoikeuden kertakäyttöisellä kutsutunnisteella. Jos sivusto käyttää muuta kuin nykyistä GitHub Pages -osoitetta, päivitä funktion `appOrigin`.
3. Julkaise päivitetty `index.html`. Kirjaudu PT:n tunnuksella, avaa **Asiakkaat**, valitse asiakas ja paina **Kutsu asiakkaaksi**. Anna asiakkaan sähköposti ja lähetä sovelluksen antama henkilökohtainen linkki asiakkaalle. Hän valitsee salasanan linkistä ja kirjautuu tämän jälkeen yhteiseltä kirjautumissivulta. Kutsu vanhenee 48 tunnissa. Saman asiakkaan uusi kutsu korvaa edellisen käyttämättömän kutsun.
4. Kutsun luoneesta ylläpitäjästä tulee asiakkaan valmentaja viesteissä. Kun asiakas on aktivoinut tilinsä, valmentaja avaa **Viestit** asiakaskortista ja asiakas avaa **Viesti valmentajalle** tililtään. Viestit päivittyvät avoimessa keskustelussa 15 sekunnin välein. Asiakas näkee tilillään aktiivisen ohjelman ja voi kirjata treenit suoraan yhteiseen työtilaan.

Kukin PT käyttää omaa ylläpitäjätiliään. Ylläpitäjät näkevät edelleen yhteisen työtilan asiakaskortit, ohjelmat ja treenimerkinnät. Viestit näkevät keskustelun asiakas ja hänelle osoitettu valmentaja. Suomessa ja englanniksi toimiva kirjautuminen on yhteinen molemmille käyttäjäryhmille.

Aiemmat ohjelmalinkit toimivat edelleen. Ne antavat pääsyn vain linkitettyyn aktiiviseen ohjelmaan ja sen treenimerkintöihin. Sovelluksen JSON-varmuuskopio sisältää työtilan asiakas- ja ohjelmatiedot. Asiakastilien kytkennät ja viestit tallentuvat erikseen Supabaseen.
