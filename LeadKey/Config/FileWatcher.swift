import Foundation

/// Watches a single file for changes and survives editors that save by replacing the file
/// (write to a temp file, then rename over the original).
final class FileWatcher {
    private let url: URL
    private let onChange: () -> Void
    private var source: DispatchSourceFileSystemObject?
    private var retryWork: DispatchWorkItem?
    private var notifyWork: DispatchWorkItem?

    init(url: URL, onChange: @escaping () -> Void) {
        self.url = url
        self.onChange = onChange
        if !arm() { scheduleRetry(after: 1, notify: true) }
    }

    isolated deinit {
        source?.cancel()
        retryWork?.cancel()
        notifyWork?.cancel()
    }

    /// Opens the file and starts watching it. Returns `false` if the file isn't there.
    @discardableResult
    private func arm() -> Bool {
        source?.cancel()
        source = nil

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return false }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .delete, .rename, .attrib],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            guard let self else { return }
            let events = self.source?.data ?? []
            if events.contains(.delete) || events.contains(.rename) {
                // The inode we watch is gone. Re-open the path after the editor finishes.
                self.scheduleRetry(after: 0.15, notify: true)
            } else {
                self.debouncedNotify()
            }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        self.source = source
        return true
    }

    private func scheduleRetry(after delay: TimeInterval, notify: Bool = false) {
        retryWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.arm() {
                if notify { self.onChange() }
            } else {
                // Still missing (for example mid-save). Keep trying, and report once it's back.
                self.scheduleRetry(after: 1, notify: true)
            }
        }
        retryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func debouncedNotify() {
        notifyWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.onChange() }
        notifyWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
    }
}
