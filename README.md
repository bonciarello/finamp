<div align="center">
  <img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" alt="Icona di Finify" width="96" />

  <h1>Finify</h1>

  <p><b>Il player musicale per Jellyfin con l'aspetto e i gesti di Spotify.</b><br />
  Fork Android di <a href="https://github.com/finamp-app/finamp">Finamp</a>.</p>

  <a href="https://github.com/bonciarello/finify/releases/latest"><b>Scarica l'ultima versione (APK)</b></a>
</div>

> [!IMPORTANT]
> Finify non contiene musica e non si collega a Spotify: serve un tuo server [Jellyfin](https://jellyfin.org).
> Non è affiliato né approvato da Spotify; il nome e lo stile sono solo un omaggio.

## Screenshot

| Home | Libreria | Playlist | Player | Coda |
| :---: | :---: | :---: | :---: | :---: |
| ![Home con scorciatoie, mix e consigli](images/finify/home.png) | ![Libreria con le playlist](images/finify/library.png) | ![Schermata di una playlist](images/finify/playlist.png) | ![Player a schermo intero](images/finify/player.png) | ![Coda di riproduzione](images/finify/queue.png) |

## Cosa cambia rispetto a Finamp

- **Stile Spotify ovunque**: tema scuro `#121212`, verde Spotify, titoli in grassetto, pulsanti a pillola, menu e coda con colori neutri.
- **Home come Spotify**: griglia di scorciatoie con le ultime playlist e album ascoltati, "I tuoi mix", "Perché hai ascoltato…". Offline mostra solo ciò che è scaricato.
- **La tua libreria**: chip Album, Artisti, Playlist, Brani e Generi; i preferiti (col cuore) restano fissati in cima.
- **Player e mini player** con barra di avanzamento sottile; il mini player compare solo quando c'è qualcosa in coda.
- **Android Auto**: si apre sulle Playlist, con le preferite in cima.
- **Aggiornamenti dall'app**: Finify controlla le release di questa repo e propone il nuovo APK.
- **Artisti separati da virgole** in app, notifica, schermata di blocco, Android Auto e Bluetooth.

Restano tutte le funzioni di Finamp: riproduzione senza pause tra i brani, download offline, transcodifica, testi sincronizzati, normalizzazione del volume, report di ascolto a Jellyfin.

## Installazione

1. Scarica `finify-….apk` (o `finamp-spotify-….apk` nelle release più vecchie) dall'[ultima release](https://github.com/bonciarello/finify/releases/latest).
2. Aprilo sul telefono e consenti l'installazione da questa fonte.
3. Accedi al tuo server Jellyfin.

Finify si installa **accanto** a Finamp ufficiale (package `com.unicornsonlsd.finamp.spotify`), quindi puoi tenerli entrambi.
Gli aggiornamenti successivi li propone l'app stessa.

### Android Auto

Android Auto mostra solo le app installate dal Play Store. Per vedere Finify:

1. Apri le impostazioni di **Android Auto** sul telefono e tocca 10 volte **Versione** per attivare la modalità sviluppatore.
2. Dal menu ⋮ apri **Impostazioni sviluppatore** e attiva **Origini sconosciute**.
3. Ricollega l'auto; se serve, attiva Finify in **Personalizza Avvio app**.

## Compilare da sorgente

Serve Flutter (vedi `pubspec.yaml`) e JDK 21.

```bash
flutter pub get
flutter build apk --debug --target-platform android-arm64
```

Per un APK release firmato serve `android/key.properties` (non incluso nella repo) con il proprio keystore; la variabile `FINAMP_ID_SUFFIX=.spotify` installa l'app accanto a Finamp ufficiale.
Le release vengono pubblicate dal workflow manuale [`release-spotify.yml`](.github/workflows/release-spotify.yml).

## Crediti e licenza

Finify è basato su [Finamp](https://github.com/finamp-app/finamp), creato da [James Harvey](https://github.com/jmshrv) e dai [contributori di Finamp](https://github.com/finamp-app/finamp/graphs/contributors).
Per problemi di Finamp stesso usa il loro [issue tracker](https://github.com/finamp-app/finamp/issues); per quelli specifici di Finify apri una issue qui.

Distribuito con licenza [Mozilla Public License 2.0](LICENSE), come Finamp.
