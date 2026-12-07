// Everything you'd want to tweak lives here: colours, sizes, icons, commands.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    // ── Font ────────────────────────────────────────────────────────────
    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12
    readonly property int smallFontSize: 9
    readonly property int iconSize: 15

    // ── Colours ─────────────────────────────────────────────────────────
    // The bar takes its colours from the current wallpaper (Theme.qml): a left-to-right
    // gradient of the wallpaper's colours, plus an accent from its most vivid one.
    readonly property bool themeFollowsWallpaper: true
    readonly property real barOpacity: 0.78   // gradient see-through-ness
    readonly property bool kittyFollowsWallpaper: true   // writes ~/.config/kitty/wallpaper-theme.conf
    readonly property bool titlebarFollowsWallpaper: true   // KDE title bars (generated "Wallpaper A/B" colour scheme)
    readonly property bool dolphinFollowsWallpaper: true    // Dolphin's own scheme "WallpaperDolphin" (new colours on next start)
    readonly property real dolphinOpacity: 0.8              // 1 = solid, lower = more see-through
    readonly property bool panelFollowsWallpaper: true      // Plasma panel/taskbar (generated Plasma Style "Wallpaper A/B")

    // Campfire palette: used until the wallpaper is sampled, or if the above is false.
    readonly property var fallback: ({
        barBg: "#b30b120e",        // deep forest, 70% (#AARRGGBB)
        panelBg: "#f00b120e",
        barBorder: "#1fb5c48a",    // faint moss edge
        pillBg: "#1a4a6a3f",       // moss tint
        pillBorder: "#33b5c48a",
        hover: "#29c3ae47",        // frog yellow-green glow
        text: "#ece3c4",           // mushroom-face cream
        textDim: "#8b8a68",        // dry grass / olive
        accent: "#f0b35a",         // campfire amber
        accentAlt: "#c8613a",      // mushroom-cap rust
        accentText: "#1a1408"
    })

    // What the widgets use (live from Theme.qml).
    readonly property color barBg: Theme.barBg
    readonly property color panelBg: Theme.panelBg
    readonly property color barBorder: Theme.barBorder
    readonly property color pillBg: Theme.pillBg
    readonly property color pillBorder: Theme.pillBorder
    readonly property color hover: Theme.hover
    readonly property color text: Theme.text
    readonly property color textDim: Theme.textDim
    readonly property color accent: Theme.accent
    readonly property color accentAlt: Theme.accentAlt
    readonly property color accentText: Theme.accentText

    // ── Shape ───────────────────────────────────────────────────────────
    readonly property int barHeight: 38
    readonly property int barRadius: 10
    readonly property int barPadding: 8      // inside the bar, left/right
    readonly property int pillHeight: 26
    readonly property int pillRadius: 7
    readonly property int gap: 8             // between pills
    readonly property int screenMargin: 8    // gap between bar and screen edges
    readonly property bool blur: true        // KWin blur behind the bar
    // OLED care (burn-in): the bar moves a few pixels every few minutes, and fades when you're away.
    readonly property bool oledBarDrift: true
    readonly property int oledBarDimAfter: 180       // seconds without keyboard/mouse; 0 = never dim
    readonly property real oledBarDimOpacity: 0.25

    // ── Behaviour ───────────────────────────────────────────────────────
    readonly property bool clock24h: true
    readonly property string dateFormat: "ddd d MMM"
    readonly property var workspaceLabels: ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
    readonly property int mediaTextWidth: 190   // px of scrolling song title (+ visualiser)
    readonly property bool mediaVisualiser: true  // cava bars in the empty space after the song title
    readonly property real mediaVisualiserGain: 1.4  // how jumpy the bars are: 1 = calm, 2 = very
    readonly property int marqueeSpeed: 35      // px per second
    readonly property real volumeStep: 0.05

    // ── Media card (click the song in the bar → MediaCard.qml) ─────────
    readonly property int mediaCardWidth: 420
    readonly property bool mediaLyrics: true          // lyrics from LRCLIB (free, no key; sends artist/title/album/length)
    readonly property int mediaLyricsHeight: 240
    readonly property real mediaLyricsLead: 0.3       // light up each line this many seconds early
    readonly property real mediaBackdrop: 0.35        // blurred cover behind the card (0 = off)

    // ── Window glow ("bloom" behind chosen apps) ────────────────────────
    // Matched against the window class, case-insensitive. e.g. ["spotify", "kitty"]
    readonly property var glowApps: ["spotify"]
    readonly property bool glowFollowsArt: true      // Spotify glows in its album-art colour
    readonly property color glowColor: "#f0b35a"    // wide soft spill (campfire amber)
    readonly property color glowCore: "#ffcf80"     // tight bright halo at the edge
    readonly property real glowStrength: 1.0        // when focused (0-1)
    readonly property real glowStrengthIdle: 0.6    // when another window is focused
    readonly property int glowSize: 90              // how far the spill reaches (px)
    readonly property int glowRadius: 14            // match the rounded corners
    readonly property bool glowReactive: true       // Spotify's glow pulses with the music (cava; services/AudioLevel.qml)
    readonly property real glowReactAmount: 1.0     // how much: 0 = still, 1 = normal, 1.5 = wild

    // ── Wallpaper switcher (waywallen) ──────────────────────────────────
    readonly property bool wallpaperShowMature: false  // Steam Workshop "Mature" items
    readonly property bool wallpaperCloseOnPick: true
    readonly property int wallpaperThumbWidth: 224
    readonly property int wallpaperThumbHeight: 126       // 16:9
    readonly property bool wallpaperShuffle: true          // switch to a random wallpaper on a timer
    readonly property int wallpaperShuffleMinutes: 60      // restarts whenever the wallpaper changes
    readonly property bool wallpaperShuffleSkipDefaults: true   // leave out Wallpaper Engine's built-in ones
    readonly property bool wallpaperShuffleSkipImages: true     // leave out still images (only animated ones)
    // Transition when switching (picker, shuffle, next/previous, voice). One of:
    // grow, outer, wipe, wave, dots, pixels, slide, "random" (from the list below) or "none".
    readonly property string wallpaperTransition: "random"
    readonly property var wallpaperTransitionRandom: ["grow", "outer", "wave", "pixels"]   // user's picks; also: wipe, dots, slide
    readonly property int wallpaperTransitionMs: 1100       // the reveal
    readonly property int wallpaperTransitionHoldMs: 1200   // wait for the real wallpaper to start under it
    readonly property int wallpaperTransitionFadeMs: 450    // then fade the still into the live one
    readonly property int wallpaperTransitionCells: 16      // rows of dots / pixel blocks

    // ── Weather (WeatherCard.qml, Open-Meteo: free, no key) ───────────────
    readonly property string weatherPlace: ""             // a town ("Brighton, UK") or "lat,lon"
    readonly property bool weatherFahrenheit: false
    readonly property string weatherWind: "mph"           // mph, kmh, ms or kn
    readonly property bool weatherInBar: true             // small icon next to the desktop numbers
    readonly property int weatherRefreshMinutes: 30
    readonly property int weatherAutoHideSeconds: 15      // when opened by voice

    // ── Lights (Tapo bulbs via ~/hey-odysseus/lights → LightsCard.qml) ───
    // Bulb pill: left click = all on/off · right click = colour wheel + each bulb · scroll = brightness.
    // Lights off while locked: lights.toml (off_when_locked), not here.
    readonly property bool lightsInBar: true
    readonly property string lightsCmd: Quickshell.env("HOME") + "/hey-odysseus/lights"
    readonly property int lightsScrollStep: 10            // % per scroll notch

    // ── Study mode (book icon in the tools pill, "hey Odysseus, study mode") ──
    // On: a "Study" desktop with Obsidian, do not disturb, the lights' focus scene, a focus timer.
    // Timer pill: left click = pause · middle = skip to the next part · right click = quiz card.
    // Off: everything back, and a line in today's Study log note.
    readonly property string studyVault: Quickshell.env("HOME") + "/Documents/Notes"
    readonly property string studyVaultName: "Notes"    // as Obsidian knows it
    readonly property bool studyOwnDesktop: true
    readonly property int studyFocusMinutes: 25
    readonly property int studyBreakMinutes: 5
    readonly property int studyLongBreakMinutes: 15
    readonly property int studyLongBreakEvery: 4             // every 4th break is a long one
    readonly property bool studyLights: true                 // lights.toml scenes below; back how they were after
    readonly property string studyFocusScene: "focus"
    readonly property string studyBreakScene: "relax"
    readonly property string studyPlaylist: ""               // one of your Spotify playlists, e.g. "lofi"; "" = no music
    readonly property var studyOpen: []                      // links or files to open too, e.g. ["https://…", "~/Documents/x.pdf"]
    readonly property bool studySound: true                  // soft chime when a block or break ends
    // Quiz card: marks your answer against your own note with a local model (Ollama). Blank URL = no AI,
    // you just compare with your note and rate yourself.
    readonly property string studyOllama: "http://localhost:11434"
    readonly property string studyModel: "qwen3:14b"

    // ── Lock screen ─────────────────────────────────────────────────────
    // The lock screen (~/.local/share/plasma/shells/qsbar.lockscreen) shows the current wallpaper
    // (videos play), these colours and the weather; services/LockData.qml hands them over.
    readonly property bool lockScreenFollowsBar: true
    readonly property bool lockScreenLyrics: true   // synced lyrics above the music pill (LRCLIB, fetched while locked)

    // ── Notifications (concept 5 + 1) ───────────────────────────────────
    // The bar is the notification server: Plasma's own popups have to be off (README).
    readonly property int notifPopupSeconds: 6         // how long a new one shows in the bar
    readonly property int notifMax: 60                  // history kept in the centre
    readonly property var notifReplyApps: ["discord"]   // clicking these opens the reply card
    readonly property bool notifReplyAutoSend: false    // also press Enter after pasting (off: you check, then Enter)
    readonly property int notifCentreWidth: 400

    // ── Commands (lists, no shell) ──────────────────────────────────────
    readonly property var cmdLauncher: ["qdbus6", "org.kde.krunner", "/App", "org.kde.krunner.App.display"]
    readonly property var cmdScreenshot: ["spectacle", "--region"]
    readonly property var cmdSettings: ["systemsettings"]
    readonly property var cmdNetwork: ["systemsettings", "kcm_networkmanagement"]
    readonly property var cmdMixer: ["pavucontrol"]
    readonly property var cmdPower: ["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "org.kde.LogoutPrompt.promptAll"]

    // ── Icons (Nerd Font / Material Design codepoints) ──────────────────
    function g(cp) { return String.fromCodePoint(cp) }
    readonly property string iLauncher: g(0xF08C7)    // arch
    readonly property string iPicker: g(0xF020A)      // eyedropper
    readonly property string iScreenshot: g(0xF0100)  // camera
    readonly property string iWallpaper: g(0xF02E9)   // image
    readonly property string iWindow: g(0xF05B4)     // window-maximize (fallback app icon)
    readonly property string iDesktop: g(0xF01C4)    // desktop-mac
    readonly property string iPrev: g(0xF04AE)
    readonly property string iPlay: g(0xF040A)
    readonly property string iPause: g(0xF03E4)
    readonly property string iNext: g(0xF04AD)
    readonly property string iMusic: g(0xF075A)
    readonly property string iVolHigh: g(0xF057E)
    readonly property string iVolMid: g(0xF0580)
    readonly property string iVolLow: g(0xF057F)
    readonly property string iVolMute: g(0xF075F)
    readonly property string iWired: g(0xF0200)      // ethernet
    readonly property string iWifi: g(0xF05A9)
    readonly property string iOffline: g(0xF05AA)    // wifi-off
    readonly property string iSettings: g(0xF0493)   // cog
    readonly property string iPower: g(0xF0425)
    readonly property string iBell: g(0xF009A)
    readonly property string iBellRing: g(0xF009E)
    readonly property string iBellOutline: g(0xF009C)
    readonly property string iDnd: g(0xF0594)        // weather-night (moon)
    readonly property string iClose: g(0xF0156)
    readonly property string iTrash: g(0xF0A7A)
    readonly property string iSend: g(0xF048A)
    readonly property string iMic: g(0xF036C)
    readonly property string iMicOff: g(0xF036D)
    readonly property string iCheck: g(0xF012C)
    readonly property string iBulb: g(0xF0335)       // lightbulb
    readonly property string iBulbOff: g(0xF0336)    // lightbulb-outline
    readonly property string iFlash: g(0xF0241)      // flash (blink a bulb)
    readonly property string iPencil: g(0xF03EB)
    readonly property string iAlbum: g(0xF0025)      // album
    readonly property string iStudy: g(0xF05DA)      // book-open-page-variant
    readonly property string iTimer: g(0xF051B)      // timer-outline
    readonly property string iCoffee: g(0xF0176)     // coffee (break)
    readonly property string iQuiz: g(0xF0625)       // help-circle-outline
}
