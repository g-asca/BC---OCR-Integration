# DTT OCR Integration — BC Extension 52000

> **Publisher:** Key For &nbsp;|&nbsp; **Version:** 28.0.0.0 &nbsp;|&nbsp; **BC Platform:** 27.0+

---

## 🇬🇧 English

### Overview
This Business Central extension automates the processing of **DDT (Documento di Trasporto)** documents through **Azure Document Intelligence** (OCR). Uploaded files are analysed by a custom Azure DI model, and the extracted data is automatically matched to BC items and used to generate warehouse receipt lines.

### Key Features
- **OCR Processing** — Upload PDF/image DDTs; the extension submits them to Azure Document Intelligence and polls for results asynchronously.
- **Item Matching** — Extracted supplier item codes are resolved to BC internal item numbers via a configurable mapping table.
- **Warehouse Integration** — Matched lines can be pushed directly to BC warehouse receipts.
- **Import Buffer** — A staging buffer holds raw OCR results before confirmation, allowing manual review and correction.
- **Field Mapping Setup** — Configurable mapping between Azure DI field names and BC document fields.
- **OCR Setup Page** — Central configuration for the Azure DI endpoint, API key, model ID, and API version.

### Object Ranges
All objects use the **52000–52008** range.

| Type | Range | Description |
|------|-------|-------------|
| Tables | 52000–52008 | Setup, document headers/lines, mapping, buffer |
| Pages | 52000–52009 | Setup, document list/card, mapping, buffer views |
| Codeunits | 52000–52004 | OCR manager, BC matcher, receipt creator, defaults, warehouse |
| Enums | 52000–52005 | OCR status, document type, field position/name, buffer status, destination type |
| PageExt | 52000 | Warehouse Receipt extension |
| TableExt | 52000 | Warehouse Receipt Header extension |

### Prerequisites
- Microsoft Dynamics 365 Business Central 27.0 or later
- An **Azure Document Intelligence** resource with a trained custom model
- The Azure DI endpoint URL, API key, and model ID

### Configuration
1. Open **DDT OCR Setup** and enter your Azure DI endpoint, API key, model ID, and API version.
2. Use **DDT OCR Document Field Setup** to map Azure DI output fields to document fields.
3. Use **DDT Item Mapping** to map supplier item codes to BC item numbers.
4. Use **DDT OCR Field Mapping Setup** for advanced field-level transformations.

### Workflow
1. Go to **DDT Document List** and upload a DDT file.
2. The extension submits the file to Azure DI and waits for analysis.
3. Extracted data lands in the **OCR Import Buffer** for review.
4. Confirm lines to create or update warehouse receipt entries.

---

## 🇮🇹 Italiano

### Panoramica
Questa estensione per Business Central automatizza l'elaborazione dei **DDT (Documenti di Trasporto)** tramite **Azure Document Intelligence** (OCR). I file caricati vengono analizzati da un modello Azure DI personalizzato e i dati estratti vengono abbinati automaticamente agli articoli di BC per generare le righe del carico di magazzino.

### Funzionalità principali
- **Elaborazione OCR** — Carica PDF/immagini di DDT; l'estensione li invia ad Azure Document Intelligence e interroga i risultati in modo asincrono.
- **Abbinamento articoli** — I codici articolo fornitore estratti vengono risolti nei numeri articolo interni di BC tramite una tabella di mapping configurabile.
- **Integrazione magazzino** — Le righe abbinate possono essere inviate direttamente ai carichi di magazzino di BC.
- **Buffer di importazione** — Un buffer temporaneo raccoglie i risultati OCR grezzi prima della conferma, consentendo revisione e correzione manuale.
- **Setup mapping campi** — Configurazione del mapping tra i nomi campo di Azure DI e i campi del documento BC.
- **Pagina Setup OCR** — Configurazione centrale per endpoint Azure DI, chiave API, ID modello e versione API.

### Range oggetti
Tutti gli oggetti usano il range **52000–52008**.

| Tipo | Range | Descrizione |
|------|-------|-------------|
| Tabelle | 52000–52008 | Setup, testate/righe documento, mapping, buffer |
| Pagine | 52000–52009 | Setup, lista/scheda documento, mapping, viste buffer |
| Codeunit | 52000–52004 | OCR manager, matcher BC, creazione carichi, default, magazzino |
| Enum | 52000–52005 | Stato OCR, tipo documento, posizione/nome campo, stato buffer, tipo destinazione |
| PageExt | 52000 | Estensione Carico Magazzino |
| TableExt | 52000 | Estensione Testata Carico Magazzino |

### Prerequisiti
- Microsoft Dynamics 365 Business Central 27.0 o successivo
- Una risorsa **Azure Document Intelligence** con un modello personalizzato addestrato
- URL endpoint Azure DI, chiave API e ID modello

### Configurazione
1. Aprire **Setup DDT OCR** e inserire l'endpoint Azure DI, la chiave API, l'ID modello e la versione API.
2. Usare **Setup Campi Documento OCR DDT** per mappare i campi di output Azure DI ai campi documento.
3. Usare **Mapping Articoli DDT** per associare i codici articolo fornitore ai numeri articolo BC.
4. Usare **Setup Mapping Campi OCR DDT** per trasformazioni avanzate a livello di campo.

### Flusso operativo
1. Aprire **Lista Documenti DDT** e caricare un file DDT.
2. L'estensione invia il file ad Azure DI e attende l'analisi.
3. I dati estratti arrivano nel **Buffer di Importazione OCR** per la revisione.
4. Confermare le righe per creare o aggiornare le voci del carico di magazzino.
