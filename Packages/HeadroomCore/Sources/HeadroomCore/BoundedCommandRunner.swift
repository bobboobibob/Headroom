import Darwin
import Foundation

public enum BoundedCommandRunner {
    public static func execute(_ executable: String, arguments: [String], input: Data = Data(),
                               timeoutSeconds: TimeInterval, maximumOutputBytes: Int = 65_536,
                               requireSuccess: Bool = true, environmentOverrides: [String: String] = [:],
                               directory: URL? = nil) -> Data? {
        let deadline = ProcessInfo.processInfo.systemUptime + max(0.01, timeoutSeconds)
        var inputPipe: [Int32] = [-1, -1], outputPipe: [Int32] = [-1, -1]
        guard pipe(&inputPipe) == 0 else { return nil }
        guard pipe(&outputPipe) == 0 else { inputPipe.forEach { Darwin.close($0) }; return nil }
        var inputOpen = true
        defer {
            if inputOpen { Darwin.close(inputPipe[1]) }
            Darwin.close(outputPipe[0])
        }
        for fd in inputPipe + outputPipe { _ = fcntl(fd, F_SETFD, FD_CLOEXEC) }
        _ = fcntl(inputPipe[1], F_SETNOSIGPIPE, 1)
        var actions: posix_spawn_file_actions_t?, attributes: posix_spawnattr_t?
        guard posix_spawn_file_actions_init(&actions) == 0 else {
            Darwin.close(inputPipe[0]); Darwin.close(outputPipe[1]); return nil
        }
        defer { posix_spawn_file_actions_destroy(&actions) }
        guard posix_spawnattr_init(&attributes) == 0 else {
            Darwin.close(inputPipe[0]); Darwin.close(outputPipe[1]); return nil
        }
        defer { posix_spawnattr_destroy(&attributes) }
        let prepared = [
            directory.map { posix_spawn_file_actions_addchdir_np(&actions, $0.path) } ?? 0,
            posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP)),
            posix_spawnattr_setpgroup(&attributes, 0),
            posix_spawn_file_actions_adddup2(&actions, inputPipe[0], STDIN_FILENO),
            posix_spawn_file_actions_adddup2(&actions, outputPipe[1], STDOUT_FILENO),
            posix_spawn_file_actions_addopen(&actions, STDERR_FILENO, "/dev/null", O_WRONLY, 0),
            posix_spawn_file_actions_addclose(&actions, inputPipe[1]),
            posix_spawn_file_actions_addclose(&actions, outputPipe[0])
        ].allSatisfy { $0 == 0 }
        let commandArguments = [executable] + arguments
        var arguments: [UnsafeMutablePointer<CChar>?] = commandArguments.map { strdup($0) }
        arguments.append(nil)
        let childEnvironment = ProcessInfo.processInfo.environment.merging(environmentOverrides) { _, override in override }
        var environment = childEnvironment.map { strdup($0.key + "=" + $0.value) } + [nil]
        defer { arguments.forEach { free($0) }; environment.forEach { free($0) } }
        var pid: pid_t = 0
        let spawned = prepared ? arguments.withUnsafeMutableBufferPointer { argv in
            environment.withUnsafeMutableBufferPointer { env in
                posix_spawn(&pid, executable, &actions, &attributes, argv.baseAddress!, env.baseAddress!)
            }
        } : EINVAL
        Darwin.close(inputPipe[0]); Darwin.close(outputPipe[1])
        guard spawned == 0 else { return nil }
        var exited = false, status: Int32 = 0
        defer {
            // The group is created atomically by spawn, so no unrelated shell
            // or QuotaView process can become a termination target.
            kill(-pid, SIGKILL)
            if !exited {
                while waitpid(pid, &status, 0) < 0 && errno == EINTR { }
            }
        }
        guard fcntl(inputPipe[1], F_SETFL, O_NONBLOCK) == 0,
              fcntl(outputPipe[0], F_SETFL, O_NONBLOCK) == 0 else { return nil }
        var written = 0, output = Data(), eof = false
        var bytes = [UInt8](repeating: 0, count: 8_192)
        while ProcessInfo.processInfo.systemUptime < deadline {
            if inputOpen, written == input.count { Darwin.close(inputPipe[1]); inputOpen = false }
            if !exited {
                let result = waitpid(pid, &status, WNOHANG)
                if result == pid { exited = true }
                else if result < 0 && errno != EINTR { return nil }
            }
            if exited && eof { return !requireSuccess || status == 0 ? output : nil }
            var descriptors = [pollfd(fd: eof ? -1 : outputPipe[0], events: Int16(POLLIN), revents: 0),
                               pollfd(fd: inputOpen ? inputPipe[1] : -1, events: Int16(POLLOUT), revents: 0)]
            let remaining = max(1, (deadline - ProcessInfo.processInfo.systemUptime) * 1_000)
            let ready = poll(&descriptors, 2, Int32(min(20, remaining)))
            if ready < 0 { if errno == EINTR { continue }; return nil }
            if inputOpen, descriptors[1].revents != 0 {
                let count = input.withUnsafeBytes { Darwin.write(inputPipe[1], $0.baseAddress!.advanced(by: written), input.count - written) }
                if count > 0 { written += count }
                else if count < 0 && ![EINTR, EAGAIN, EWOULDBLOCK].contains(errno) {
                    Darwin.close(inputPipe[1]); inputOpen = false
                }
            }
            if !eof, descriptors[0].revents != 0 {
                let count = Darwin.read(outputPipe[0], &bytes, bytes.count)
                if count == 0 { eof = true }
                else if count > 0 {
                    guard count <= maximumOutputBytes - output.count else { return nil }
                    output.append(bytes, count: count)
                } else if ![EINTR, EAGAIN, EWOULDBLOCK].contains(errno) { return nil }
            }
        }
        return nil
    }
}
