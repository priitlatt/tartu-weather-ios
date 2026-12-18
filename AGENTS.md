# TartuWeatheri arendusjuhised

Juhised kehtivad kogu iOS-i repos. Suhtle kasutajaga vaikimisi eesti keeles. Kasuta koodis ingliskeelseid nimesid.

## Töö ulatus

- Loe enne muudatuste tegemist seotud faile ja kontrolli tööpuu seisu. Säilita kasutaja pooleliolevad muudatused.
- Kui kasutaja palub teostada plaani sammu, kasuta võimalusel oskust `teosta-samm`. Loe juurkausta suhtes paikneva faili `var/PLAAN.md` üldosa, valitud sammu, selle eeldusi ja kontrollikriteeriume.
- Kui oskus puudub, järgi sama töövoogu käsitsi. Kui plaan puudub ja ülesanne on antud ainult numbrina, küsi sammu kirjeldust koos eelduste ja kontrollidega. Muude ülesannete puhul lähtu kasutaja kirjeldusest.
- Teosta ainult valitud samm. Täitmata eelduse korral nimeta puuduv samm ja peatu. Juba lõpetatud sammu ära korda ilma vastava soovita. Väljalaskekontrolli võib korrata iga versiooni jaoks.
- Hoia ehitamine ja testimine sõltumatuna kohalikest kaustadest `var/`, `.agents/` ja Androidi projektist.

## Kood ja kasutajaliides

- Rakenduse lähtekood asub kaustas `TartuWeather/`. Kasuta SwiftUI-d, nelja tühikuga taanet, tüüpidele PascalCase’i ning meetoditele ja omadustele camelCase’i. Eelista `let`-i ja väldi valikuliste väärtuste sundavamist.
- Hoia vaate kohalik olek kujul `@State private var`. Eralda võrgupäringud, salvestamine, dekodeerimine ja ilmaarvutused vaadetest. Kasuta URLSessionit ja Swift Concurrencyt. Arvesta projekti vaikimisi `MainActor`-isolatsiooniga.
- Säilita iPhone’i ja iPadi tugi ning iOS 27.3 alampiir, kui ülesanne ei nõua nende muutmist. Ära muuda kõrvalise töö käigus allkirjastust ega arendustiimi.
- Lisa kasutajale nähtavad tekstid String Catalogi eesti ja inglise keeles. Kasuta süsteemi tekstistiile ning kontrolli pikki tõlkeid ja suuremat teksti. Anna ikoonnuppudele ja graafikutele arusaadavad VoiceOveri kirjeldused.

## Ilmaandmete käsitlemine

- Võrdle vajaduse korral käitumist kõrvalprojekti `../tartu_weather_android/app/src/main/java/ee/priitlatt/tartuweather/` koodi ja `app/src/test/` testidega. Hoia vajalikud testandmed iOS-i testisihtmärgi ressurssides.
- Tõlgenda API ajatemplid Unix-sekunditena. Kuva mõõtmise aeg ajavööndis `Europe/Tallinn` ja vorminda arvud kasutaja piirkonna järgi. Erista mõõtmise aega allalaadimise ajast.
- Kuva puuduva näidu asemel kriips. Säilita tegelik nullväärtus. Hinda üksiku anduri vanust ja kogu mõõtmise aegumist eraldi. Tuulenool näitab suunda, kuhu tuul puhub.
- Säilita värskendusvea korral viimane korras mõõtmine. Kaamera tõrge ei tohi takistada ilmanäitude kuvamist.

## Kontroll ja lõpetamine

1. Kasuta Xcode’i projektitööriistu ning Apple’i API-de kontrollimiseks `DocumentationSearch`-i. Kirjuta loogikatestid Swift Testinguga kausta `TartuWeatherTests/` ja kasutajaliidese testid XCUIAutomationiga kausta `TartuWeatherUITests/`.
2. Kasuta automaattestides salvestatud vastuseid, asendatavat andmeallikat ja fikseeritud aega. Kontrolli päris teenust eraldi, kui ülesanne seda nõuab.
3. Koodimuudatuste järel ehita projekt tööriistaga `BuildProject` ja käivita mõjutatud testid. Plaanisammu puhul täida lisaks kõik sammu kontrollid. Ainult dokumentatsiooni muutes kontrolli failiteid, linke ja juhiste vastavust projektile.
4. Loe enne plaani uuendamist valitud lõik uuesti. Märgi ainult selle sammu ruut `[x]`, kui ehitus, testid ja nõutud kontrollid õnnestusid. Lisa tulemused ja kõrvalekalded sammu alla. Puuduliku kontrolli korral jäta ruut avatuks ning kirjelda, mis jäi tegemata.
5. Vaata muudatused üle. Kokkuvõttes nimeta tehtud töö, kontrollide tulemused ja piirangud. Uuenda README-d, kui muutusid rakenduse võimalused või käivitusjuhised.
