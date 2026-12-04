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

Kun yhteinen työtila on käytössä, ylläpitäjät pääsevät samoihin tietoihin omilla tunnuksillaan. Asiakas käyttää vain hänelle jaettua aktiivisen ohjelman linkkiä. Treenimerkinnät näkyvät ylläpitäjille päivityksen jälkeen. Kun asiakkaalle annetaan uusi ohjelma, aiemman ohjelman linkki lakkaa toimimasta. Jaa uusi linkki asiakaskortista.
