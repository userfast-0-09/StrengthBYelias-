# Strength by Elias

[Avaa valmennussovellus](https://userfast-0-09.github.io/StrengthBYelias-/)

## Valmentajan ensimmäinen asiakas

1. Kirjaudu omalla sähköpostiosoitteellasi ja salasanallasi. Ylläpitäjät näkyvät kirjautumisen jälkeen kohdassa **Työtila**. Älä julkaise tunnuksia tai kutsulinkkejä lähdekoodissa.
2. Valitse **Lisää asiakas**, täytä nimi tai nimimerkki ja tavoite. Käytä asiakaskortin **Kutsu asiakkaaksi** -toimintoa ja toimita kertakäyttöinen linkki henkilölle yksityisesti. Pelkkä ohjelmalinkki avaa ainoastaan treenit ja niiden merkinnät.
3. Valitse **Ohjelmat**. Käytä valmista pohjaa tai hae liike kirjoittamalla sen nimi. Tallenna ohjelma ja valitse **Jaa asiakkaille**. Voit valita useita asiakkaita. Uusi ohjelma korvaa aiemman aktiivisen version ja sen jakolinkin.
4. Valitse asiakaskortista **Ravinto** ja **Aseta tavoitteet**. Syötä sovitut päivätavoitteet, ateriaohje sekä enintään viisi seurattavaa tapaa. Asiakas kirjaa itse ateriat, makrot, veden, askeleet ja tavat. **Raportit** sisältää alkukartoituksen, viikkoraportit ja palautteen. **Kehitys** näyttää mittausten sekä liikkeiden historian.
5. Lisää tapaaminen kohtaan **Kalenteri**. Ajat ovat Suomen aikaa. Viikoittainen sarja luo erilliset tapahtumat. Vie tapahtuma tai valittu viikko .ics-tiedostona. Kalenterivienti on kertaluonteinen.
6. **Vain PT** sisältää molempien ylläpitäjien nähtävissä olevat muistiinpanot ja maksut. **Maksut** näyttää maksettujen ja avointen summat sekä käyntipakettien saldot. Merkitse maksut ja käynnit käsin. Voit viedä maksut CSV-tiedostona.

## Tiedot ja käyttöönotto

- Valitse **Päivitä** nähdäksesi työtilan viimeisimmät muutokset. Keskustelut päivittyvät automaattisesti ja näkyvät vain asiakkaalle sekä kutsun luoneelle PT:lle.
- Yhteisen työtilan varmuuskopio sisältää asiakkaat, ohjelmat ja treenimerkinnät. Lataa päiväkirja erikseen. Päiväkirjan vienti on arkistokopio, eikä ohjelmien palautus palauta poistuneiden asiakkaiden päiväkirjoja. Säilytä ladatut asiakastiedot suojatussa paikassa.
- Paikallisen tilan tiedot ovat erillään yhteisestä työtilasta. Käytä sitä kokeiluun. Siirto selaimesta yhteiseen työtilaan koskee vain asiakkaita, ohjelmia ja treenimerkintöjä.
- Uudessa asennuksessa noudata [Supabase-ohjetta](SUPABASE.md) ja suorita sen jälkeen [valmennuspäiväkirjan tietokanta-asennus](supabase/coaching.sql). Aseta Auth-palvelun sallittuihin palautusosoitteisiin oman julkaisun osoite ja polku. Salasanan palautus edellyttää toimivaa sähköpostilähetystä.
- Sovellus toimii suoraan tiedostosta `index.html`. Testaa sovellus projektin juuresta komennolla `node tests/app.cjs`. Tiedosto `tests/access.sql` testaa lokin käyttöoikeuksia testiprojektissa, jossa on ylläpitäjä. Testi peruu muutokset lopuksi.

## Salasanan palautus

Avaa [palautussivu](https://userfast-0-09.github.io/StrengthBYelias-/?palautus=1) ja pyydä palautusviesti omalla sähköpostiosoitteellasi. Kopioi viestin painikkeesta alkuperäinen linkki avaamatta sitä. Liitä se vain sovelluksen palautussivulle. Käytetty linkki täytyy uusia. Palautussivu hyväksyy vain tähän projektiin osoitetun palautuslinkin. Jos ylläpitäjä haluaa mahdollistaa myös suoran avauksen sähköpostista, Auth-asetusten Site URL ja Redirect URLs -kohtiin kuuluu sovelluksen osoite https://userfast-0-09.github.io/StrengthBYelias-/ loppuviivoineen.

## Valokuvat

Kuvat on tallennettu sovelluksen omiin tiedostoihin. Molemmat on kuvannut Eduardo Cano Photo Co. ja ne ovat käytettävissä [Unsplash-lisenssillä](https://unsplash.com/license).

- [Kuntosali ja levytanko](https://unsplash.com/photos/a-gym-with-a-barbell-and-weight-plates-AzX5iNFYBMY)
- [Levytangon lähikuva](https://unsplash.com/photos/a-close-up-of-a-barbell-on-a-gym-floor-gP9rAnGJBRo)
