// Wallpaper theme: live colours. ~/.config/quickshell/scripts/spotify-theme.py rewrites colors.css when
// the wallpaper changes; this notices within a few seconds and fades Spotify to the new colours.
(function wallpaperLiveColours() {
    const EVERY_MS = 3000, FADE_MS = 900;
    let last = null;
    async function check() {
        let text;
        try {
            text = await (await fetch("colors.css?t=" + Date.now(), { cache: "no-store" })).text();
        } catch (e) { return; }
        if (last !== null && text !== last) {
            const link = document.querySelector("link.userCSS[href^='colors.css']");
            if (link) {
                document.documentElement.classList.add("qsbar-fade");
                link.href = "colors.css?t=" + Date.now();
                setTimeout(() => document.documentElement.classList.remove("qsbar-fade"), FADE_MS + 200);
            }
        }
        last = text;
    }
    check();
    setInterval(check, EVERY_MS);
})();
