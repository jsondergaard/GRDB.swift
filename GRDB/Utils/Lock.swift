#if FullFoundation || !canImport(FoundationEssentials)
import Foundation

typealias Lock = NSLock
typealias RecursiveLock = NSRecursiveLock
#else
#if os(Windows)
import WinSDK
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(Android)
import Android
#endif

/// The role of `NSLock`, which is in full Foundation.
final class Lock: PlatformLock, @unchecked Sendable {
    init() {
        super.init(recursive: false)
    }
}

/// The role of `NSRecursiveLock`, which is in full Foundation: the thread
/// that holds the lock can take it again.
final class RecursiveLock: PlatformLock, @unchecked Sendable {
    init() {
        super.init(recursive: true)
    }
}

class PlatformLock {
    #if os(Windows)
    private let section = UnsafeMutablePointer<CRITICAL_SECTION>.allocate(capacity: 1)
    #else
    private let mutex = UnsafeMutablePointer<pthread_mutex_t>.allocate(capacity: 1)
    #endif
    
    fileprivate init(recursive: Bool) {
        #if os(Windows)
        // A critical section is always recursive.
        InitializeCriticalSection(section)
        #else
        var attributes = pthread_mutexattr_t()
        pthread_mutexattr_init(&attributes)
        pthread_mutexattr_settype(&attributes, Int32(recursive ? PTHREAD_MUTEX_RECURSIVE : PTHREAD_MUTEX_NORMAL))
        pthread_mutex_init(mutex, &attributes)
        pthread_mutexattr_destroy(&attributes)
        #endif
    }
    
    deinit {
        #if os(Windows)
        DeleteCriticalSection(section)
        section.deallocate()
        #else
        pthread_mutex_destroy(mutex)
        mutex.deallocate()
        #endif
    }
    
    func lock() {
        #if os(Windows)
        EnterCriticalSection(section)
        #else
        pthread_mutex_lock(mutex)
        #endif
    }
    
    func unlock() {
        #if os(Windows)
        LeaveCriticalSection(section)
        #else
        pthread_mutex_unlock(mutex)
        #endif
    }
    
    func withLock<R>(_ body: () throws -> R) rethrows -> R {
        lock()
        defer { unlock() }
        return try body()
    }
    
    func synchronized<T>(
        _ message: @autoclosure () -> String = #function,
        _ block: () throws -> T)
    rethrows -> T
    {
        try withLock(block)
    }
}
#endif
