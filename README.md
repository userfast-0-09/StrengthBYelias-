# Strength by Elias

[Etusivu](https://strengthbyelias.netlify.app/) · [Avaa valmennussovellus](https://strengthbyelias.netlify.app/valmennus/)

**Testivaihe. Käytä vain esimerkkitietoja.** Julkaisualustan vaihto ei siirrä tilejä tai treenitietoja. Rekisterinpitäjän ja palveluntarjoajan yhteystiedot sekä käsittelyn ehdot on täydennettävä ennen asiakaskäyttöä.

## Luo käyttäjä

Etusivun painike ja kirjautumisen vieressä oleva **Luo käyttäjä** avaavat saman lomakkeen. Käyttäjänimi ja vähintään 12 merkin yksilöllinen salasana riittävät. Tallenna palautusavain. Jos salasana unohtuu, valitse **Unohditko salasanan? → Palauta käyttäjänimellä luotu tili**. Vahvistetulle sähköpostitilille voi pyytää linkin. Älä jaa linkkejä tai avaimia kenellekään.

Henkilökohtaisen tilin luominen ei tilaa valmennusta. Kutsun voi liittää myöhemmin omasta päiväkirjasta. Erilliset treenit voi ladata tai poistaa. Yhteisten tietojen käyttäminen edellyttää omaa kutsua. Testitilille ei anneta valmentajan oikeuksia.

## Valmentajan ensimmäinen asiakas

1. Kirjaudu valmentajan käyttäjänimellä tai omalla sähköpostiosoitteellasi ja salasanallasi. Ota käyttöön tunnistussovellus ja vaihda aloitussalasana kirjautumisen yhteydessä. Ylläpitäjät näkyvät kirjautumisen jälkeen kohdassa **Työtila**. Älä julkaise tunnuksia tai kutsulinkkejä lähdekoodissa.
2. Valitse **Lisää asiakas**, täytä nimi tai nimimerkki ja tavoite. Käytä asiakaskortin **Kutsu asiakkaaksi** -toimintoa ja toimita kertakäyttöinen linkki henkilölle yksityisesti. Kutsu on voimassa 48 tuntia. Pelkällä ohjelmalinkillä ei enää pääse treenitietoihin.
3. Voit aloittaa suoraan asiakaskortista kohdasta **Käytä esimerkkipohjaa**. Tallenna muokattu ohjelma ja vahvista **Anna ohjelma**. Usealle asiakkaalle voit jakaa ohjelman kohdasta **Ohjelmat**. Käytä valmista pohjaa tai hae liike kirjoittamalla sen nimi. Tallenna ohjelma ja valitse **Jaa asiakkaille**. Voit valita useita asiakkaita. Uusi ohjelma korvaa aiemman aktiivisen version.
4. Valitse asiakaskortista **Ravinto** ja **Aseta tavoitteet**. Asiakkaan täytyy ensin sallia ravintoseuranta. Syötä sovitut päivätavoitteet, ateriat aamupalasta iltapalaan sekä enintään viisi seurattavaa tapaa. Asiakas kirjaa itse ateriat, makrot, veden, askeleet ja tavat. **Raportit** sisältää alkukartoituksen, viikkoraportit ja palautteen. **Kehitys** näyttää mittausten sekä liikkeiden historian.
5. Lisää tapaaminen kohtaan **Kalenteri**. Ajat ovat Suomen aikaa. Viikoittainen sarja luo erilliset tapahtumat. Vie tapahtuma tai valittu viikko .ics-tiedostona. Kalenterivienti on kertaluonteinen.
6. **Vain PT** sisältää molempien ylläpitäjien nähtävissä olevat muistiinpanot ja maksut. **Maksut** näyttää maksettujen ja avointen summat sekä käyntipakettien saldot. Merkitse maksut ja käynnit käsin. Voit viedä maksut CSV-tiedostona.

## Tiedot ja käyttöönotto

- Valitse **Päivitä** nähdäksesi työtilan viimeisimmät muutokset. Keskustelut päivittyvät automaattisesti ja näkyvät vain asiakkaalle sekä kutsun luoneelle PT:lle.
- Yhteisen työtilan varmuuskopio sisältää asiakkaat, ohjelmat ja treenimerkinnät. Lataa päiväkirja erikseen. Päiväkirjan vienti on arkistokopio, eikä ohjelmien palautus palauta poistuneiden asiakkaiden päiväkirjoja. Säilytä ladatut asiakastiedot suojatussa paikassa.
- Paikallisen tilan tiedot ovat erillään yhteisestä työtilasta. Käytä sitä kokeiluun. Siirto selaimesta yhteiseen työtilaan koskee vain asiakkaita, ohjelmia ja treenimerkintöjä.

## Valokuvat

Kuvat on tallennettu sovelluksen omiin tiedostoihin. Molemmat on kuvannut Eduardo Cano Photo Co. ja ne ovat käytettävissä [Unsplash-lisenssillä](https://unsplash.com/license).

- [Kuntosali ja levytanko](https://unsplash.com/photos/a-gym-with-a-barbell-and-weight-plates-AzX5iNFYBMY)
- [Levytangon lähikuva](https://unsplash.com/photos/a-close-up-of-a-barbell-on-a-gym-floor-gP9rAnGJBRo)

## Julkaisu ja testaus

- [Tietokanta ja tunnistautuminen](SUPABASE.md). Valmennus on osoitteessa `/valmennus/`. Tietosuoja ja valmennuksen ehdot ovat poluissa `/tietosuoja/` ja `/ehdot/`. Ainoastaan etusivu kuuluu sivukarttaan.
- GitHubin `main` on lähdekoodi. Julkaisun nimi Netlifyssä on `strengthbyelias`. Tarkista, onko GitHub liitetty tähän projektiin ennen kuin luot uuden julkaisun. Käsin ladattu versio ei päivity pelkällä GitHub-muutoksella. `netlify.toml` käyttää Node 22:ta ja julkaisee vain erikseen valitut sivut ja kuvat kansiosta `dist`. Asetus `URL` tuottaa etusivun, robots.txt:n ja molempien sivukarttojen osoitteet. Esikatselujulkaisut eivät lataa valmennussovellusta.
- Kirjautuminen toimii osoitteessa [strengthbyelias.netlify.app/valmennus/](https://strengthbyelias.netlify.app/valmennus/). GitHub Pages ohjaa tavalliset kirjautumislinkit sinne ilman tunnisteita. Pyydä vanhan osoitteen kutsut ja palautuslinkit uudelleen. Paikallinen kokeilu säilyy omassa selaimessa vanhassa osoitteessa. Katso [Supabasen osoiteasetukset](SUPABASE.md).
- Testaa `node tests/pages.cjs && node tests/app.cjs && node scripts/build.cjs`. Muutettuasi sovelluksen sisäistä JavaScriptiä tarkista se ja hyväksy uusi CSP-tiiviste komennolla `node tests/pages.cjs --update`.
- Kehitystestejä varten asenna erilliseen hakemistoon `@electric-sql/pglite@0.6.4` ja `playwright` sekä Chromium. Aseta `NODE_PATH` osoittamaan testiriippuvuuksiin ja tarvittaessa `CHROMIUM_PATH` selaimeen. Aja `node tests/database.cjs` ja `node tests/ui.cjs`. Ne käyttävät testidataa. Älä aja SQL-testejä tuotannossa.
- Ennen asiakaskäyttöä vahvista tietosuojan ja ehtojen sisältö, erityisesti tiedot vastuutahosta, käsittelyperusteet, käyttöoikeudet, säilytys, palveluntarjoajien sopimukset, siirrot, varmuuskopiot, poistot ja asiakkaiden yhteyskanava. Tarkista tarjouksen ja sopimuksen menettely. Sivulla ei ole tilausta tai kassaa.
