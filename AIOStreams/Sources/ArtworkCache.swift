import Foundation

/**
 * The renderer saves every picture on disk under its address and never asks the server for it again, whatever
 * Settings → Cache says. With Save what you browse (or its artwork) off, the app removes those files before
 * each start of the page, so pictures are fetched anew. Not while the page runs: it still draws from them.
 */
enum ArtworkCache {
    private static let key = "artwork.dontKeep"

    /// Tells the app whether the page saves artwork, at the start and whenever that changes.
    static let script = """
    (() => {
      if (window.top !== window) return;
      let told = null;
      const tell = () => {
        if (!window.aiostreamsApp) return;
        const on = localStorage.getItem('aiostreams-web-cache') !== 'false'
          && localStorage.getItem('aiostreams-web-cache-artwork') !== 'false';
        if (on === told) return;
        told = on;
        window.aiostreamsApp.send({ type: 'artwork-saving', on });
      };
      // Hears each change as it is made: the app may be closed right after.
      for (const name of ['setItem', 'removeItem']) {
        const write = Storage.prototype[name];
        Storage.prototype[name] = function (...args) {
          write.apply(this, args);
          tell();
        };
      }
      tell();
    })();
    """

    static func saving(_ on: Bool) {
        UserDefaults.standard.set(!on, forKey: key)
    }

    /// Call only while the page is stopped.
    static func clearIfOff() {
        guard UserDefaults.standard.bool(forKey: key),
              let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        else { return }
        // Where the renderer keeps them (RendererView: Caches/renderer).
        let pictures = caches.appendingPathComponent("renderer/pictures", isDirectory: true)
        guard FileManager.default.fileExists(atPath: pictures.path) else { return }
        do {
            try FileManager.default.removeItem(at: pictures)
            AppLog.info("app", "artwork saving is off: cleared the renderer's pictures")
        } catch {
            AppLog.warn("app", "couldn't clear the renderer's pictures: \(error.localizedDescription)")
        }
    }
}
