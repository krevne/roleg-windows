# Roleg Windows

Færre spørsmål om Bing, færre tilbod i Windows og ein rolegare startmeny.
For private Windows 11-maskiner med 64-bits Windows PowerShell 5.1 eller PowerShell 7.

**[Last ned ZIP](https://github.com/krevne/roleg-windows/archive/refs/heads/main.zip)** · [Sjå alle innstillingane](Innstillingar.ps1) · [Testresultat](https://github.com/krevne/roleg-windows/actions/workflows/windows.yml)

## Neste gong du er ved PC-en

Har du alt køyrt Windows- og Edge-oppsettet, kan du gå rett til **3-Analyse.cmd**. Pakk ut den nye ZIP-fila først. Du treng ikkje køyre dei to første skripta på nytt.

| Startfil | Rettar | Kva skjer |
| --- | --- | --- |
| **1-Windows.cmd** | Vanleg brukarkonto | Viser forslag til endringar i Windows for denne brukaren. Vel sjølv om du vil gjennomføre eller angre. |
| **2-Edge.cmd** | Administrator for endringar | Viser og kan endre lokale Edge-reglar for heile PC-en. |
| **3-Analyse.cmd** | Vanleg brukarkonto | Måler ressursbruk og skriv ein rapport. Endrar ingen innstillingar. |

### Samanlikn tomgang med vanleg bruk

1. Etter innlogging, vent om lag fem minutt til oppstarten har roa seg. Lukk programma du sjølv har opna. Dobbeltklikk på **3-Analyse.cmd** og la maskina stå i ro under målinga.
2. Rapporten opnar seg i Notisblokk. Bak denne ligg eit kort samandrag med CPU, tilgjengeleg RAM og dei åtte største prosessgruppene. Lukk Notisblokk og det første terminalvindauget. Opne dei nettsidene og dokumenta du vanlegvis brukar. Køyr **3-Analyse.cmd** ein gong til når dei er ferdig lasta.
3. Begge filene ligg i `%LOCALAPPDATA%\RolegWindows\Rapportar`. Lim inn stien i adressefeltet i Filutforskar. Kvar rapport har eige tidspunkt og filnamn.

Sjå først på tilgjengeleg RAM, CPU og kva prosessar som bruker mest privat fysisk minne. Sjå tala i samanheng med om maskina faktisk blir treg. Korte toppar i «Sider/s» kan òg kome av at program blir lasta inn. Ikkje summer tenestene som køyrer i same prosess. Eit program som berre står under installerte appar seier lite om ressursbruken.

Rapporten tek fem målingar med tre sekund mellom kvar, og les prosessane éin gong mot slutten. Han viser dessutan kva registerverdiar som samsvarer med oppsettet. Ein beskjed om at noko ikkje kunne lesast betyr at rapporten er ufullstendig. App-listene kan mangle til dømes portable program og program installerte berre for andre brukarar.

Rapporten blir berre lagra lokalt. Han kan innehalde namn på program, pakkar og tenester. Les gjennom før deling. Del gjerne berre dei to første delane ved feilsøking. Hald rapportane utanfor offentlege GitHub-saker.

## Første gongs oppsett

1. Last ned ZIP-fila. Kontroller at ho kjem frå dette repoet. Sjå gjennom koden før du køyrer han som administrator. Dersom Windows merker nedlastinga som blokkert, kan du høgreklikke på den kontrollerte ZIP-fila, velje **Egenskaper** og krysse av for **Fjern blokkering** før du pakkar ut.
2. Vel **Pakk ut alle**. Hald filene samla i ei lokal mappe du stolar på. Ikkje køyr frå ZIP-visinga.
3. Logg inn på kontoen som skal bruke PC-en. Dobbeltklikk på **1-Windows.cmd**. Kontroller kontonamnet øvst. Les lista og skriv **JA** for å ta i bruk endringane. Enter åleine avsluttar utan endringar.
4. Lagre arbeidet i nettlesaren. Lukk Edge. Høgreklikk på **2-Edge.cmd** og vel **Kjør som administrator**. Skriv **JA** dersom du vil ta i bruk Edge-reglane for alle på PC-en. Du kan bruke ein annan administratorkonto her.
5. Logg ut og inn att eller start maskina på nytt. Køyr dei same filene på nytt og trykk Enter etter førehandsvisinga for å sjå kva som står att.

Du kan bruke berre éin av delane. Gjenta første skript for kvar brukar som skal ha Windows-oppsettet. På ein delt PC gjeld Edge-delen alle brukarane. Hald deg til private maskiner du administrerer sjølv.

## Kva blir endra?

| Del | Omfang | Kva skriptet prøver å slå av |
| --- | --- | --- |
| Windows | Innlogga brukar | Velkomst etter oppdateringar, forslag om å fullføre oppsettet, appreklame, tips, widgetknapp, nett- og Store-forslag i søk og kampanjebanner i Filutforskar |
| Edge | Heile maskina | Kampanjar for å byte til Bing eller Edge, produktforslag, nyheiter, handletips, Rewards, sidepanel, førehandsstart og bakgrunnskøyring |

Ingen appar blir installerte eller fjerna. Oppsettet endrar ikkje den valde søkjemotoren, passord, favorittar, OneDrive-synkronisering, Defender, SmartScreen eller Windows Update. Vanlege tryggleiksvarsel er framleis på. Nokre kontopåminningar i Start og meldingar frå synkroniseringsleverandørar i Filutforskar kan bli skjulte. Sjekk synkroniseringsstatus i OneDrive-ikonet.

Skripta lastar ikkje ned kode, sender ingen data og legg ikkje att ein bakgrunnsprosess. Kvar startfil bruker RemoteSigned berre i sin eigen PowerShell-prosess. Ikkje endre permanent køyringspolicy for å bruke skripta.

## Sjekk at det fungerer

- Opne Edge og skriv `edge://policy` i adressefeltet. Klikk på knappen for å laste inn reglane på nytt. Finn **DefaultBrowserSettingsCampaignEnabled**, sjekk at verdien er **false** eller **0** og at status er **OK**. Denne regelen gjeld spørsmålet om å gjere Bing til standard.
- Opne `edge://settings/search` og sjekk at ønskt søkjemotor står der. Vel Google manuelt om nødvendig. Ei ny fane kan framleis ha logo og søkjefelt.
- Opne Start, søk etter ei lokal fil og sjekk kva forslag som kjem opp. Sjekk også at e-post, vanlege snarvegar og innloggingar fungerer som før.
- Lokale reglar kan gjere at Edge viser «Administrert av organisasjonen». Ingen konto eller PC blir registrert hos ein organisasjon av skripta.

**Avgrensingar.** Førehandsvisinga samanliknar registerverdiar. Ho kan ikkje stadfeste kva Edge og Windows faktisk viser. Støtta varierer med Windows-versjon, Edge-versjon og profil. Enkelte reglar kan stå som ignorerte. Etter større oppdateringar kan du sjå over lista og eventuelt køyre oppsettet på nytt.

## Dersom Windows nektar tilgang

Fekk du `UnauthorizedAccessException` i den første utgåva? Pakk ut den oppdaterte ZIP-fila i ei ny mappe. Køyr **1-Windows.cmd** på nytt på same konto med vanlege rettar. Kopien frå førre køyring ligg i registeret og blir lesen automatisk.

Ved nekta skrivetilgang les skriptet verdien ein gong til. Er han uendra, får du ei gul åtvaring med namn og registersti. Skriptet held fram og viser talet på fullførte og hoppa over til slutt. Kontroller åtvaringa dersom talet er større enn null. Ikkje ta eigarskap over registernøklar eller endre tilgangane. Viss det gjeld `TaskbarDa`, kan du høgreklikke på oppgåvelinja, opne **Innstillinger for oppgavelinjen** og slå av **Widgeter** der om valet finst.

## Angre

Opne same startfil med same tilgang, skriv **ANGRE** og trykk Enter. For Windows må du vere på same brukarkonto. For Edge må du igjen bruke administrator. Logg ut og inn att etterpå.

Før første endring tek skriptet ein lokal kopi av dei DWORD-verdiane som skal endrast. `missing` i lista betyr at verdien mangla. Ved angring fjernar skriptet berre ein slik verdi, aldri heile registernøkkelen. Tomme nøklar kan stå att. Kopien ligg i verdien `Original` under

- `HKCU\Software\Krevne\RolegWindows\v1\Windows`
- `HKLM\Software\Krevne\RolegWindows\v1\Edge`

Gjenteken bruk bevarer første kopi for kvar verdi. Ved andre skrivefeil prøver skriptet å rulle tilbake denne køyringa og beheld kopien. Angring hoppar over verdiar som har fått ein annan verdi enn både originalen og null. Kopien for slike konfliktar blir verande. Ved fullført angring blir kopien tømd. Dette er ein avgrensa kopi av innstillingane, ikkje ei full sikkerheitskopiering av PC-en.

## PowerShell

Køyr analysen utan å opne Notisblokk. Kommandoen returnerer filstien.

```powershell
.\Analyse.ps1 -Samples 5 -IntervalSeconds 3
```

Køyr frå den utpakka mappa. Standard er førehandsvising. Byt ut `Preview` med `Apply` eller `Undo` for å gjennomføre endringar direkte utan meny. Bruk administrator for skriving under Edge.

```powershell
.\Roleg.ps1 -Scope Windows -Mode Preview
```

```powershell
.\Roleg.ps1 -Scope Edge -Mode Preview
```

## Testar og referansar

Køyr den lokale testen frå rotmappa på Windows. Han bruker ein unik mellombels nøkkel under HKCU og ryddar opp etter seg. Testen kontrollerer førehandsvising, gjenteken bruk, sikkerheitskopi, angring, konfliktar, simulert skrivefeil, uventa datatypar og ugyldige kopiar.

```powershell
.\tests\Test.ps1
```

Analysetesten bruker ei mellombels mappe. Han sjekkar gruppering av prosessar, lesing av ressursbruk, tenester, nye rapportfiler og handtering av manglande måledata. Han publiserer ingen rapport.

```powershell
.\tests\Test-Analyse.ps1
```

- [Microsoft om kampanjar for Bing og Edge](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-policies/defaultbrowsersettingscampaignenabled)
- [Microsoft om tilrådingar frå Edge](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-policies/spotlightexperiencesandrecommendationsenabled)
- [Microsoft om varsel i Windows](https://support.microsoft.com/nb-no/windows/experience/notifications-and-do-not-disturb-in-windows)
- [Registerverdiar for Windows-forslag, samanlikna med Win11Debloat](https://github.com/Raphire/Win11Debloat/blob/master/Regfiles/Disable_Windows_Suggestions.reg)
