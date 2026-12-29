# Strength by Elias

[Etusivu](https://userfast-0-09.github.io/StrengthBYelias-/) · [Avaa valmennussovellus](https://userfast-0-09.github.io/StrengthBYelias-/valmennus/)

## Valmentajan ensimmäinen asiakas

1. Kirjaudu valmentajan käyttäjänimellä tai omalla sähköpostiosoitteellasi ja salasanallasi. Vaihda salasana kohdasta **Oma tili**. Ylläpitäjät näkyvät kirjautumisen jälkeen kohdassa **Työtila**. Älä julkaise tunnuksia tai kutsulinkkejä lähdekoodissa.
2. Valitse **Lisää asiakas**, täytä nimi tai nimimerkki ja tavoite. Käytä asiakaskortin **Kutsu asiakkaaksi** -toimintoa ja toimita kertakäyttöinen linkki henkilölle yksityisesti. Pelkkä ohjelmalinkki avaa ainoastaan treenit ja niiden merkinnät.
3. Voit aloittaa suoraan asiakaskortista kohdasta **Käytä esimerkkipohjaa**. Tallenna muokattu ohjelma ja vahvista **Anna ohjelma**. Usealle asiakkaalle voit jakaa ohjelman kohdasta **Ohjelmat**. Käytä valmista pohjaa tai hae liike kirjoittamalla sen nimi. Tallenna ohjelma ja valitse **Jaa asiakkaille**. Voit valita useita asiakkaita. Uusi ohjelma korvaa aiemman aktiivisen version ja sen jakolinkin.
4. Valitse asiakaskortista **Ravinto** ja **Aseta tavoitteet**. Syötä sovitut päivätavoitteet, ateriat aamupalasta iltapalaan sekä enintään viisi seurattavaa tapaa. Asiakas kirjaa itse ateriat, makrot, veden, askeleet ja tavat. **Raportit** sisältää alkukartoituksen, viikkoraportit ja palautteen. **Kehitys** näyttää mittausten sekä liikkeiden historian.
5. Lisää tapaaminen kohtaan **Kalenteri**. Ajat ovat Suomen aikaa. Viikoittainen sarja luo erilliset tapahtumat. Vie tapahtuma tai valittu viikko .ics-tiedostona. Kalenterivienti on kertaluonteinen.
6. **Vain PT** sisältää molempien ylläpitäjien nähtävissä olevat muistiinpanot ja maksut. **Maksut** näyttää maksettujen ja avointen summat sekä käyntipakettien saldot. Merkitse maksut ja käynnit käsin. Voit viedä maksut CSV-tiedostona.

## Tiedot ja käyttöönotto

- Valitse **Päivitä** nähdäksesi työtilan viimeisimmät muutokset. Keskustelut päivittyvät automaattisesti ja näkyvät vain asiakkaalle sekä kutsun luoneelle PT:lle.
- Yhteisen työtilan varmuuskopio sisältää asiakkaat, ohjelmat ja treenimerkinnät. Lataa päiväkirja erikseen. Päiväkirjan vienti on arkistokopio, eikä ohjelmien palautus palauta poistuneiden asiakkaiden päiväkirjoja. Säilytä ladatut asiakastiedot suojatussa paikassa.
- Paikallisen tilan tiedot ovat erillään yhteisestä työtilasta. Käytä sitä kokeiluun. Siirto selaimesta yhteiseen työtilaan koskee vain asiakkaita, ohjelmia ja treenimerkintöjä.
- Uudessa asennuksessa noudata [Supabase-ohjetta](SUPABASE.md) ja suorita sen jälkeen [valmennuspäiväkirjan tietokanta-asennus](supabase/coaching.sql). Aseta Auth-palvelun sallittuihin palautusosoitteisiin oman julkaisun osoite ja polku. Salasanan palautus edellyttää toimivaa sähköpostilähetystä.
- Avaa paikallinen kokeilu osoitteessa `/valmennus/?tila=paikallinen` staattisella palvelimella. Testaa sovellus projektin juuresta komennolla `node tests/app.cjs`. Tiedosto `tests/access.sql` testaa lokin käyttöoikeuksia testiprojektissa, jossa on ylläpitäjä. Kahden ylläpitäjän testiympäristössä `tests/coaching-flow.sql` testaa asiakkaan kutsun, viestit, ohjelman ja käyttöoikeudet. Molemmat testit peruuttavat tietokantamuutokset lopuksi.

## Salasanan palautus

Avaa [palautussivu](https://userfast-0-09.github.io/StrengthBYelias-/valmennus/?palautus=1), anna tilin sähköpostiosoite ja paina **Lähetä palautuslinkki**. Avaa uusimman viestin linkki, kirjoita uusi salasana kahdesti ja paina **Vaihda salasana**. Kirjaudu uudella salasanalla. Käytettyä tai vanhentunutta linkkiä varten pitää pyytää uusi viesti.

Älä jaa palautuslinkkiä tai kopioi sitä lomakkeeseen. Valmennus tarkistaa sähköpostin linkistä saadun istunnon Supabase Authissa ennen salasanan kysymistä. Jos linkki vie osoitteeseen `localhost`, tarkista ensin seuraavat asetukset ja pyydä sitten uusi viesti.

Julkaisun osoite on `https://userfast-0-09.github.io/StrengthBYelias-/valmennus/`. Supabase Authin **URL Configuration** -kohdassa aseta **Site URL** tähän osoitteeseen ja salli sama tarkka polku kohdassa **Redirect URLs**. Säilytä myös viimeinen kauttaviiva. Älä salli kaikkia samalla verkkotunnuksella olevia projekteja yleismerkillä.

## Valokuvat

Kuvat on tallennettu sovelluksen omiin tiedostoihin. Molemmat on kuvannut Eduardo Cano Photo Co. ja ne ovat käytettävissä [Unsplash-lisenssillä](https://unsplash.com/license).

- [Kuntosali ja levytanko](https://unsplash.com/photos/a-gym-with-a-barbell-and-weight-plates-AzX5iNFYBMY)
- [Levytangon lähikuva](https://unsplash.com/photos/a-close-up-of-a-barbell-on-a-gym-floor-gP9rAnGJBRo)

## Julkaisu

Etusivu ja sen esimerkkitreeni eivät lataa asiakastietoja. Vain etusivu kuuluu sivukarttaan. Käyttöoikeudet tarkistetaan Supabasessa. Valmentajat käyttävät yhteistä työtilaa. Asiakaskortin poistaminen katkaisee pääsyn valmennukseen. Erikseen tallennetut tilit, viestit ja viedyt varmuuskopiot pitää huomioida tietojen poistopyynnöissä.

GitHub Pages julkaisee staattiset tiedostot suoraan main-haarasta. Etusivu on osoitteessa `https://userfast-0-09.github.io/StrengthBYelias-/`. Aiemmin juureen osoittaneet kutsut ja ohjelmalinkit ohjataan saman sivuston valmennuspolkuun. Pidä projektipolku ja kirjainkoko muuttumattomina.

GitHub Pages ei käsittele salasanoja tai maksutietoja. Tunnistautumispyynnöt lähtevät selaimesta suoraan Supabaseen HTTPS-yhteydellä. Selain estää lomakkeiden suorat lähetykset ja rajoittaa sovelluksen verkkopyynnöt oman Supabase-projektin osoitteeseen. Salasanat tai palvelinavaimet eivät kuulu versiohallintaan. Supabasen palvelinfunktiot julkaistaan erikseen. Jos palvelusta tulee kaupallinen, tarkista [GitHub Pagesin käyttörajoitukset](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits) ja valitse käyttöön sopiva julkaisupalvelu.

Kun muokkaat valmennuksen sovellusskriptiä, päivitä sen sallittu tarkistussumma komennolla `node tests/pages.cjs --update`. Tarkista julkaisu ennen vientiä komennoilla `node tests/app.cjs` ja `node tests/pages.cjs`.

Tarkista julkaisun jälkeen etusivu ja sivukartta komennolla `python3 tests/sitemap.py`. Testi vertaa julkaistuja tiedostoja paikalliseen versioon. Päivitä `sitemap.xml`-tiedoston `lastmod` etusivun merkittävien sisältömuutosten yhteydessä. Lähetä Google Search Consolen URL-etuliiteresurssissa vain `sitemap.xml`. Projektin alikansiossa oleva robots.txt ei hallitse koko GitHub-verkkotunnusta. Tarkista erikseen Googlen käsittely sivustokarttaraportista.

Jos otat myöhemmin käyttöön oman verkkotunnuksen, tarkista DNS ja HTTPS ja vaihda osoite etusivun metatiedoissa, sivukartassa, robots-tiedostossa, osoitetestissä, Supabasen palautusosoitteissa ja kummankin Edge Functionin sallitussa alkuperässä. Testaa kirjautuminen ja kutsulinkit uudelleen ennen osoitteen jakamista. Vahvista omistajuus Google Search Consolessa ja lähetä uuden osoitteen sivukartta.

Täydennä ennen asiakaskäyttöä rekisterinpitäjän tiedot, käsittely- ja säilytyskäytännöt sekä tietosuojaseloste. Testaa sähköpostin toimitus valmennustiimin ulkopuolisella testitilillä. Käytä ulkoisille vastaanottajille omaa SMTP-palvelua.
