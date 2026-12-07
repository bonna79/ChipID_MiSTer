# ChipID Reader (MiSTer)

Core diagnostico indipendente che legge il **Unique Chip ID a 64 bit** della Cyclone V
tramite l'IP ufficiale Intel/Altera **ALTCHIP_ID** e lo mostra a schermo.

| Caratteristica | Specifica |
|---|---|
| FPGA | Cyclone V (5CSEBA6U23I7) |
| Schede | DE10-Nano, MultiSystem 2, SuperStation One |
| Clock | 50 MHz (CLK_50M tramite PLL 1:1, richiesta dal framework sys) |
| Chip ID | 64 bit, 16 caratteri esadecimali |
| Video | 320x240, 15,625 kHz / 59,64 Hz (31,25 kHz con `forced_scandoubler=1`), HDMI via scaler MiSTer |
| Internet / `/dev/mem` / account | Nessuno: la lettura avviene interamente nella logica FPGA |

## Schermata

- **ID grande** (2x) + versione raggruppata `XXXX-XXXX-XXXX-XXXX`
- **DATA_VALID**: valore grezzo dell'uscita `data_valid` dell'IP (1 = lettura completata)
- **STATUS**
  - `READING...` in corso
  - `READ OK` lettura riuscita
  - `ERROR - NO DATA_VALID` data_valid non arrivato entro 100 ms (timeout)
  - `WARNING - BLANK ID` data_valid=1 ma ID tutto 0 o tutto F (valore non plausibile)
- **READ CYCLES**: clock da rilascio reset a data_valid (atteso ~0x42-0x45)
- **READ COUNT**: letture completate dall'accensione
- LED utente: fisso = OK, lampeggio lento = lettura, lampeggio rapido = errore/blank

OSD: `Re-read Chip ID` ripete la lettura (resetta l'IP); `Reset` idem.

## Build

L'IP `altchip_id.v` è codice Intel e **non è incluso nel repo**: viene copiato
dall'installazione Quartus prima della compilazione (`tools/fetch_altchip_id.sh`).

- **GitHub Actions**: `.github/workflows/build.yml` (Docker `theypsilon/quartus-lite-c5:17.0.2`,
  fallback all'immagine `-heavy` se quella slim non contiene la libreria IP). L'.rbf esce come artifact.
- **Locale**: `tools/fetch_altchip_id.sh` e poi `quartus_sh --flow compile ChipID.qpf`.

Testi e font sono generati da `tools/gen_roms.py` (rigenera `rtl/font_rom.sv` e `rtl/screen_rom.sv`;
`--preview out.png` crea un'anteprima della schermata).

## Struttura

```
ChipID.sv              top (emu), hps_io, OSD
rtl/chipid_reader.sv   controller ALTCHIP_ID: reset, timeout, latch, stato
rtl/video_timing.sv    timing 15/31 kHz da 50 MHz
rtl/text_display.sv    renderer testo 40x30 + ID 2x
rtl/font_rom.sv        font 5x7 (generato)
rtl/screen_rom.sv      testo statico (generato)
sys/                   framework Template_MiSTer
```

## Note

- Il valore mostrato è `chip_id[63:0]` così come lo restituisce l'IP (nibble più significativo a sinistra).
  Altri strumenti potrebbero mostrarlo con ordine dei byte diverso.
- `ID_VALUE` dell'IP è usato solo in simulazione; su hardware viene letto il fuse reale.
