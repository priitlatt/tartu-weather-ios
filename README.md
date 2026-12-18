# Tartu Ilm iOS-ile

Tartu Ilm on arendamisel olev iPhone’i ja iPadi rakendus. Selle eesmärk on näidata [Tartu Ülikooli ilmajaama](https://meteo.physic.ut.ee/) viimaseid mõõtmisi ja möödunud ööpäeva ilma Tartus.

**Praegune seis.** SwiftUI põhivaade kuvab eesti või inglise keeles pealkirja ja lingi Tartu Ülikooli ilmajaamale. Ilmaandmete laadimine ja kuvamine on veel teostamata.

## Käivitamine

1. Ava macOS-is `TartuWeather.xcodeproj` Xcode’i versiooniga, mis toetab projekti vormingut ja iOS 27.3 SDK-d.
2. Vali skeem `TartuWeather` ning iPhone’i või iPadi simulaator, mille süsteemiversioon on vähemalt 27.3.
3. Käivita rakendus klahvidega **⌘R**. Füüsilisel seadmel käivitamiseks kontrolli rakenduse sihtmärgi jaotises *Signing & Capabilities* arendustiimi ja allkirjastust.
4. Käivita testid klahvidega **⌘U**. Üksustestid asuvad kaustas `TartuWeatherTests/` ja kasutajaliidese testid kaustas `TartuWeatherUITests/`. Käivitustest kontrollib põhivaadet mõlemas keeles.

## Arendusplaan

| Kavandatud versioon | Võimalused |
|---|---|
| 0.1 | Hetkeilm, käsitsi värskendamine ja viimase mõõtmise vaatamine võrguühenduseta |
| 0.2 | Ööpäeva graafikud, detailvaated, kaamerapilt ning keele ja välimuse seaded |
| 0.3 | Kaamerapildi suurendamine ja jagamine, kiirvideo ning avakuva vidinad |
| 1.0 | Külma-, tuule- ja vihmahoiatused |

## Andmeallikad

| Allikas | Kavandatud kasutus |
|---|---|
| [Ilmajaama mõõtmised](https://meteo.physic.ut.ee/api/v1/now) | Viimased näidud, nende vanus ja 24 tunni mõõteread |
| [Kaamera andmed](https://meteo.physic.ut.ee/api/v1/camera) | Viimase kaadri tunnus ja võtteaeg |
| [Ööpäeva video andmed](https://meteo.physic.ut.ee/webcam/uus/day.json) | Kiirvideo asukoht |

## Arendajale

Tööjuhised on failis [AGENTS.md](AGENTS.md). Kui töökoopias on olemas `var/PLAAN.md` ja Codexi oskus `.agents/skills/teosta-samm/`, saab ühe sammu käivitada käsuga `$teosta-samm 01`. Asenda `01` soovitud sammu numbriga.

Plaan ja oskus on praegu kohalikud ning võivad värskest kloonist puududa. Rakenduse ehitamine ja testimine ei sõltu neist ega Androidi võrdlusprojektist.
