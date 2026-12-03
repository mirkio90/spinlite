# SpinLite: guida completa

SpinLite è un conta giri economico per launcher Beyblade X. Legge il segno ottico sull'albero del launcher con un sensore QRE1113, calcola gli RPM con un ESP32-C3 e li manda al telefono via Bluetooth, con lo stesso profilo del Bey Battle Pass BX-09. Le app esistenti funzionano senza modifiche.

Leggi prima la sezione [Limiti](#limiti): cosa misura SpinLite non è esattamente ciò che misura la trottola.

## 1. Distinta base

La lista completa, con link per ordinare, requisiti e prezzi, è in **[hardware/BOM.md](../hardware/BOM.md)**.

In breve: ESP32-C3 SuperMini, sensore **QRE1113 analogico**, LiPo 1S, TP4056 con protezione, interruttore, due tasti, OLED, scatola piatta stampata, viti M2. **Circa 17-21 €**, 15-19 € senza OLED.

## 2. Cablaggio

![Schema di cablaggio](img/cablaggio.svg)

| Da | A |
| --- | --- |
| Sensore VCC | 3V3 della SuperMini (non 5V: l'uscita deve restare entro la scala dell'ADC) |
| Sensore GND | GND |
| QRE1113 **OUT**, oppure TCRT5000 **AO** | GPIO3 (sul TCRT il pin DO resta scollegato) |
| Uscita del modulo di ricarica (TP4056 con protezione) | pin 5V della SuperMini, tramite l'interruttore |
| Tasto di presenza, premuto dal pistoncino | GPIO5 e GND |
| Tasto esterno | GPIO9 e GND, in parallelo al BOOT |
| OLED SDA / SCL (opzionale) | GPIO6 / GPIO7, alimentazione 3V3 |

Note:

- Collega l'uscita (OUT+ / OUT-) del TP4056, non i pin B+/B- della batteria, al resto del circuito. La LiPo va su B+/B-.
- Il sensore deve stare su GPIO3: sul C3 l'ADC in modalità continua funziona solo su ADC1 (GPIO0-4).
- **GPIO4 resta scollegato.** La lettura della batteria è spenta nel firmware (`PIN_BATTERY = -1`): l'app vede la batteria piena e l'OLED non mostra la percentuale. Vedi [lettura della batteria (opzionale)](#lettura-della-batteria-opzionale).
- Il **tasto di presenza è obbligatorio**: senza, ogni lancio viene scartato. Vedi [presenza della trottola](presenza-trottola.md).
- **Collega la USB della SuperMini solo con l'interruttore spento.** Il pin 5V della SuperMini è collegato alla USB: con l'interruttore acceso, i 5 V della USB arrivano all'OUT+ del TP4056 e da lì alla LiPo, senza il controllo di carica. La protezione del TP4056 stacca verso 4,3 V, ma è un'emergenza, non un caricatore. La ricarica normale passa dalla USB-C del TP4056, con l'interruttore come vuoi.
- Pull-up: non servono resistenze esterne. GPIO5 usa il pull-up interno, GPIO9 quello del BOOT, l'OLED ha i suoi sull'I2C.
- Ordine dei pin e passi di saldatura nella scatola: [scatola piatta, collegamenti](scatola-piatta.md#7-collegamenti).

### Lettura della batteria (opzionale)

Di serie **non c'è**: servirebbe un partitore a componenti volanti (100k dal pin 5V a GPIO4, 100k da GPIO4 a GND, un condensatore tra GPIO4 e GND) e nella scatola piatta non ha una sede. Il TP4056 con protezione stacca comunque la cella quando è scarica.

Chi la vuole lo monta e compila con `-DPIN_BATTERY=4` (per esempio `PLATFORMIO_BUILD_FLAGS=-DPIN_BATTERY=4`). La SuperMini legge la batteria solo con la sua USB scollegata: con la USB vede i 5 V e segna 100%. Va bene anche un "voltage sensor module" già fatto, impostando `BATTERY_DIVIDER_RATIO` al suo rapporto (5 per quelli da 0-25 V).

### Corrente di carica del TP4056

I moduli TP4056 escono di fabbrica con la resistenza di programmazione da 1,2 kΩ: caricano a **1 A**. Sulla 502030 da circa 250 mAh sono 4C, mentre le LiPo piccole reggono di solito 1C al massimo, e durano di più a 0,5C. A 4C la cella scalda, invecchia presto e può gonfiarsi. **Prima di collegare la batteria cambia la resistenza.**

| Resistenza (sigla) | Corrente | Sulla 502030 |
| --- | --- | --- |
| 1,2 kΩ (`122`, di serie) | 1000 mA | 4C: no |
| 4,7 kΩ (`472`) | circa 250 mA | 1C: il limite |
| **10 kΩ (`103`)** | **circa 130 mA** | **0,5C: consigliata**, carica completa in circa 2 ore e mezza |

Sul modulo classico USB-C (scritta "4056" sulla scheda) è la **R3**, sotto il chip U1, accanto a C4: è collegata al pin 2 (PROG), il secondo da sinistra nella fila col pallino del pin 1.

1. **Verifica:** modulo staccato da tutto, tester in ohm tra il pin 2 del chip e la piazzola "−". Circa 1,2 kΩ: va cambiata.
2. **Togli la vecchia:** metti una goccia abbondante di stagno sulla punta del saldatore e appoggiala in modo da toccare insieme i due capi della resistenza. Si sciolgono tutti e due e la resistenza scivola via, o resta attaccata alla punta.
3. **Metti la nuova** (SMD 0603, va bene anche una 0805): stagna una piazzola, tieni la resistenza con la pinzetta, scalda la piazzola stagnata finché la resistenza si appoggia, poi salda l'altro capo.
4. **Ricontrolla** col tester tra pin 2 e "−": deve leggere circa 10 kΩ.

Se un modulo si rovina, prendine un altro: costano pochi centesimi. Durante le prime cariche tocca ogni tanto la batteria: deve restare a temperatura ambiente.

## 3. Montaggio sul launcher

Serve un launcher con la **porta del Battle Pass**: i Takara Tomy a corda e con ingranaggi interni ce l'hanno, gli starter Hasbro europei no.

**Versione attuale: la [scatola piatta](scatola-piatta.md)**, un corpo basso che si aggancia alla porta con due clip e contiene sensore, tasto di presenza ed elettronica. Ha la sede per l'OLED e un tasto esterno. Non serve forare nulla. Non è ancora stata stampata.

Le scatole precedenti, sulla base LaunchLab e laterale, restano come archivio in [hardware/README.md](../hardware/README.md): non hanno il tasto di presenza, che lì richiederebbe di forare la base, quindi il firmware attuale non registra lanci.

### Cosa legge il sensore

Attraverso la finestrella della porta il sensore vede un **anello bianco/nero interno al launcher**, 1-2 mm sotto la superficie. Con ogni probabilità è lo stesso che legge il Battle Pass vero (deduzione: nessun teardown lo conferma). Non serve applicare nastro: il segno è già lì.

- Il numero di settori neri per giro dell'anello **non è documentato** dalle fonti. Il default del firmware è `marks` = 1.
- Per verificarlo: scrivi `fronti`, fai fare all'albero **un giro lento a mano** (segna un riferimento) e conta i fronti validi. Se sono più di uno, imposta `set marks <numero>` e poi `salva`.
- Il valore misurato è la rotazione dell'**albero del launcher**, non della trottola: vedi i limiti in fondo.

## 4. Installazione del firmware

Ci sono quattro versioni: sensore **QRE1113** (quello della scatola piatta) o **TCRT5000**, ciascuno con o senza OLED. Cambia solo la soglia di partenza `minmark`: 200 per il QRE1113 (LaunchLab usa 80, ma sul nostro prototipo la radio Bluetooth fa cali fino a 90 conteggi a disco fermo) e 150 per il TCRT5000. Se cambi sensore e ricarichi il firmware, le soglie salvate per l'altro sensore vengono ignorate.

### Web flasher (il più semplice)

Apri il [web flasher](../flasher/) con Chrome o Edge, collega la SuperMini via USB, scegli la versione e segui le istruzioni. Adesso: <https://mirkio90.github.io/spinlite/flasher/>.

### PlatformIO

```
pio run -e spinlite_qre -t upload       # QRE1113 (consigliato)
pio run -e spinlite_qre_oled -t upload  # QRE1113 con display OLED
pio run -e spinlite -t upload           # TCRT5000
pio run -e spinlite_oled -t upload      # TCRT5000 con display OLED
pio device monitor                 # console seriale, 115200
```

### Arduino IDE

- Scheda: **ESP32C3 Dev Module**, core `esp32` **3.x**.
- Attiva **USB CDC On Boot**.
- Installa la libreria **NimBLE-Arduino 2.x**.
- Apri `firmware/spinlite/spinlite.ino`. Per il QRE1113 definisci `SPINLITE_SENSOR_QRE=1`, per l'OLED `SPINLITE_OLED=1` (in cima a `config.h`).

Se la scheda non viene riconosciuta, tieni premuto BOOT mentre colleghi il cavo USB.

Per provare scheda, firmware e app **prima di avere il sensore**: [prova senza sensore](prova-senza-sensore.md), con il comando `test` e un solo filo.

## 5. Taratura con la console seriale

Collegati a 115200 baud (`pio device monitor`, o un qualsiasi terminale seriale).

**Senza cavo:** la pagina [diagnosi](https://mirkio90.github.io/spinlite/debug.html) (Chrome o Edge, computer o Android) si collega via Bluetooth e mostra lo stato in diretta, il **segnale del sensore** di ogni rotazione (2 s, con i fronti validi e scartati), una diagnosi automatica e la stessa console di questa sezione. È il modo più comodo per tarare sul launcher, a batteria. Durante la misura il dispositivo non trasmette: i dati arrivano subito dopo. Il pulsante "Scarica cattura" salva tutto in un file JSON.

| Comando | Cosa fa |
| --- | --- |
| `aiuto` | elenco dei comandi |
| `stato` | fase, livello, rumore, ampiezza, isteresi, frequenza misurata, batteria, BLE |
| `raw [s]` | stampa livello, rumore, ampiezza, isteresi, fase e RPM a 20 Hz per `s` secondi (default 10); un tasto qualsiasi lo ferma. Serve per tarare |
| `fronti` | accende/spegne la stampa di ogni fronte: `FRONTE,tempo_ms,periodo_us,rpm,ampiezza,valido/scartato` |
| `set <parametro> <valore>` | cambia un parametro |
| `salva` | salva i parametri in memoria (NVS) |
| `default` | torna ai valori di fabbrica e cancella quelli salvati |
| `storico` | stampa lo storico dei lanci |
| `cancella` | azzera lo storico |
| `presenza` | stato del tasto della trottola, contatto e armamento: vedi [presenza della trottola](presenza-trottola.md) |

### Parametri di `set`

| Parametro | Default | A cosa serve |
| --- | --- | --- |
| `marks` | 1 | segni ottici per giro dell'albero |
| `minmark` | 200 (QRE1113), 150 (TCRT5000) | ampiezza minima di un segno, in conteggi ADC. Più bassa = più sensibile, ma più falsi segni |
| `minrpm` | 1000 | sotto questa velocità non parte un lancio |
| `maxrpm` | 40000 | periodi più brevi di questo limite sono scartati come disturbo |
| `endpct` | 30 | il lancio finisce quando la velocità scende a questa percentuale del picco |
| `endgap` | 250 | il lancio finisce se per questi millisecondi non arrivano segni |
| `quiet` | 1000 | ms senza rotazioni prima del riarmo (copre il riavvolgimento della corda) |
| `single` | 0 | 0 = il picco è calcolato su 3 giri, 1 = su un giro singolo |

Esempio: `set minmark 200` poi `salva`.

### Procedura

1. Scrivi `raw`. Vedi livello, rumore e ampiezza.
2. Gira l'albero **a mano**, piano. Il segno deve far salire l'ampiezza.
3. Controlla la **distanza** del sensore: nella scatola piatta dipende da come è fissato nel vassoio. Con il TCRT5000 si regola anche la vite (il trimmer del LM393 non conta: noi leggiamo AO). L'obiettivo è un'ampiezza dei segni **ben sopra `minmark`** e un rumore basso a riposo.
4. Scrivi `fronti` e gira ancora l'albero. Devi vedere un fronte valido per ogni segno, nessun fronte valido a riposo. Scrivi di nuovo `fronti` per spegnere la stampa.
5. Fai un lancio vero, con la trottola inserita. Il tasto di presenza deve essere collegato: senza, compare `SCARTATO`. Se va, `salva`.

Se `stato` segnala il sensore scollegato, controlla cavi e alimentazione del modulo.

### Riga per ogni lancio

Dopo ogni lancio la console stampa una riga CSV:

```
LANCIO,rpm,rpm3giri,giro_singolo,giri,durata_ms,segno_min,fine
```

- `rpm`: il valore di picco usato (secondo `single`).
- `rpm3giri`: picco su 3 giri.
- `giro_singolo`: picco su un giro.
- `giri`: giri contati.
- `durata_ms`: durata del lancio.
- `segno_min`: ampiezza minima di segno incontrata (indica se sei vicino alla soglia).
- `fine`: motivo della fine del lancio.

## 6. LED e pulsante

LED blu della scheda (GPIO8):

- lampeggio breve ogni 2 s: pronto, con la trottola inserita;
- acceso fisso: misura in corso;
- doppio lampeggio: è arrivato un risultato;
- lampeggio rapido: guasto del sensore.

Finché la trottola non è inserita il LED resta spento e l'OLED mostra `ATTESA`.

Pulsante **BOOT** (GPIO9) o tasto esterno, dopo l'avvio: ogni pressione cambia pagina dell'OLED (ultimo → massimo → info). Tenuto premuto all'accensione, mette la scheda in modalità di programmazione.

Durante la misura OLED, Bluetooth e memoria restano fermi, per non disturbare il segnale analogico. Tutto avviene dopo il risultato.

## 7. App compatibili

SpinLite si annuncia come il Battle Pass originale e funziona con:

- [BeyGear](https://beygear.app/bey-battle-pass/)
- Spin Meter
- Beyblader Helper
- 321GoShoot
- la [dashboard web di SpinLite](../) (<https://mirkio90.github.io/spinlite/>)
- la [dashboard di MarkChan0225](https://github.com/MarkChan0225/beyblade-tachometer-web)

Il nome Bluetooth è `BEYBLADE_TOOL01`, quello del dispositivo originale, perché alcune app lo cercano per nome. Se hai anche un Battle Pass vero e vuoi distinguerli, cambia `SPINLITE_BLE_NAME`, per esempio con `-DSPINLITE_BLE_NAME=\"MIO_SPINLITE\"` in `build_flags` di `platformio.ini`. Poi alcune app potrebbero non trovarlo.

Alla connessione SpinLite manda subito lo stato, poi stato e storico completo dopo ogni lancio.

## Limiti

- **Misuriamo l'albero del launcher, non la trottola.** Gli RPM sono quelli del launcher, non quelli che la trottola avrà dopo lo stacco.
- Anche il Battle Pass originale, con i launcher a corda, **sovrastima** gli RPM reali: la verifica indipendente di SpiningDays lo mostra, per via del rimbalzo del riavvolgimento. Vedi <https://note.com/spiningdays/n/nb40b4beb37d2>. Non confrontare i numeri di SpinLite con quelli di altri strumenti come se fossero la stessa grandezza.
- La **percentuale della batteria è una stima**: viene da una tabella approssimata tensione-carica per una LiPo, interpolata.
- **Nulla di questo è ancora provato su hardware vero** (stato del progetto: vedi README).

Cose del C3 che ti possono confondere:

- A riposo il segnale del sensore può stare **saturo a circa 4095**. È normale: l'ADC a 12 dB arriva a circa 2,5 V e il sensore a riposo può stare sopra. È il segno scuro che abbassa la tensione.
- Alimentando dal pin 5V con la LiPo (3,7-4,2 V) si passa dall'LDO della scheda. Funziona, ma sotto circa **3,5 V** la tensione a 3V3 cala e le misure possono peggiorare. Da verificare sulla tua scheda.
- Non tenere a massa GPIO2, GPIO8 o GPIO9 all'accensione (strapping).
- Sotto 2,5 V sul pin batteria il firmware assume "interruttore spento, alimentato da USB" e non mostra la percentuale.

## Crediti e licenze

- SpinLite è **MIT**.
- Ispirato a [LaunchLab](https://github.com/shadohead/launchlab) (shadohead), che usa soglie adattive sul segnale analogico. Usato solo come fonte di idee.
- [BRD](https://github.com/printfChins/Beyblade-RPM-Detector-Device) di printfChins è **GPL-3.0**: consultato per confrontare i valori del protocollo, nessun codice copiato.
- Il protocollo Battle Pass è stato ricostruito dalla documentazione di [MarkChan0225](https://github.com/MarkChan0225/beyblade-tachometer-web) e dallo [script Python di danielbyomujuni](https://github.com/danielbyomujuni/beyblade-x-beybattlepass-python).
- I supporti sensore di LaunchLab sono CC BY-SA (derivati dal lavoro di Migbello), linkati e non copiati.
- La scatola piatta riprende idee e quote funzionali da [Beyblade-Dragoon-RPM](https://github.com/Luciandraw/Beyblade-Dragoon-RPM) di Luciandraw (modelli CC BY-NC-SA, non copiati). Il tasto di presenza deve idee anche a [OpenRip](https://github.com/moon-lite/OpenRip); [bx-tacho](https://github.com/dazchi/bx-tacho) (GPL-3.0) è stato solo consultato.
- Progetto non affiliato a Takara Tomy né a Hasbro.
