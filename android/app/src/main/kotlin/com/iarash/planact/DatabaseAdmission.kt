package com.iarash.planact

import java.io.Closeable
import java.io.File
import java.io.RandomAccessFile
import java.nio.channels.FileLock
import java.nio.channels.OverlappingFileLockException
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.UUID

/** One broker per canonical lock path in this JVM. OS locks arbitrate other processes.
 * Leases are capabilities, not thread ownership (Flutter calls cross worker threads).
 * Connections MUST close before releasing their lease. No timed lease stealing.
 */
internal class DatabaseAdmission(private val root: File, private val syncDirectory: (File) -> Unit = {}) {
    data class State(val generation: Long, val replacement: String?)
    private data class Entry(val exclusive: Boolean, val parent: String?, val generation: Long)
    private val leases = mutableMapOf<String, Entry>()
    private var descriptor: RandomAccessFile? = null
    private var osLock: FileLock? = null
    private var waitingWriters = 0
    private val monitor = Object()
    private val stateFile get() = File(root, "generation")

    inner class Lease internal constructor(val token: String, val generation: Long) : Closeable {
        override fun close() = release(token)
    }

    fun acquire(exclusive: Boolean = false, parent: String? = null,
                recovery: Boolean = false, timeoutMillis: Long = 30000): Lease {
        require(timeoutMillis in 0..30000)
        val deadline = System.nanoTime() + timeoutMillis * 1000000
        synchronized(monitor) {
            if (exclusive) waitingWriters++
            try {
                while (true) {
                    if (parent != null) {
                        val owner = checkNotNull(leases[parent]) { "Unknown admission owner" }
                        check(owner.exclusive && owner.parent == null)
                        check(!exclusive) { "Nested lock upgrade is forbidden" }
                        val state = readState()
                        check(state.replacement == null || state.replacement == parent)
                        return issue(false, parent, state.generation)
                    }
                    val available = if (exclusive) leases.isEmpty()
                        else leases.values.none { it.exclusive } && waitingWriters == 0
                    if (available && (osLock != null || tryOsLock(exclusive))) {
                        try {
                            val state = readState()
                            check(state.replacement == null || (exclusive && recovery)) {
                                "Database replacement requires recovery"
                            }
                            val lease = issue(exclusive, null, state.generation)
                            try {
                                if (state.replacement != null) writeState(State(state.generation, lease.token))
                                return lease
                            } catch (error: Throwable) {
                                leases.remove(lease.token)
                                throw error
                            }
                        } catch (error: Throwable) {
                            if (leases.isEmpty()) unlock()
                            throw error
                        }
                    }
                    val remaining = deadline - System.nanoTime()
                    check(remaining > 0) { "Database admission timed out" }
                    monitor.wait(minOf(25, maxOf(1, remaining / 1000000)))
                }
            } finally { if (exclusive) waitingWriters-- }
        }
    }

    private fun issue(exclusive: Boolean, parent: String?, generation: Long): Lease {
        val token = UUID.randomUUID().toString()
        leases[token] = Entry(exclusive, parent, generation)
        return Lease(token, generation)
    }

    private fun tryOsLock(exclusive: Boolean): Boolean {
        root.mkdirs()
        val file = RandomAccessFile(File(root, "database.lock"), "rw")
        try {
            val lock = try { file.channel.tryLock(0, Long.MAX_VALUE, !exclusive && stateFile.exists()) }
                catch (_: OverlappingFileLockException) { null }
            if (lock == null) { file.close(); return false }
            descriptor = file
            osLock = lock
            // First creation always takes the exclusive OS lock; never an
            // unbounded secondary lock or a shared-reader initialization race.
            if (!stateFile.exists()) writeState(State(0, null))
            return true
        } catch (error: Throwable) { file.close(); osLock = null; descriptor = null; throw error }
    }

    private fun readState(): State {
        val parts = stateFile.readText().trim().split("\n")
        check(parts.size == 3 && parts[0] == "planact-admission-1") { "Invalid admission state" }
        val generation = parts[1].toLong()
        check(generation >= 0)
        val replacement = parts[2].takeUnless { it == "-" }
        if (replacement != null) UUID.fromString(replacement)
        return State(generation, replacement)
    }

    private fun writeState(state: State) {
        val temporary = File(root, "generation.new")
        RandomAccessFile(temporary, "rw").use {
            it.setLength(0)
            it.writeBytes("planact-admission-1\n${state.generation}\n${state.replacement ?: "-"}\n")
            it.fd.sync()
        }
        Files.move(temporary.toPath(), stateFile.toPath(), StandardCopyOption.ATOMIC_MOVE,
            StandardCopyOption.REPLACE_EXISTING)
        syncDirectory(root)
    }

    fun beginReplacement(token: String): Long = synchronized(monitor) {
        val entry = checkNotNull(leases[token])
        check(entry.exclusive && entry.parent == null)
        check(leases.values.none { it.parent == token }) { "Close connections before replacement" }
        val state = readState()
        check(state.generation < Long.MAX_VALUE)
        val next = state.generation + 1
        writeState(State(next, token))
        next
    }

    fun commitReplacement(token: String) = synchronized(monitor) {
        val entry = checkNotNull(leases[token])
        check(entry.exclusive && entry.parent == null)
        val state = readState()
        check(state.replacement == null || state.replacement == token)
        writeState(State(state.generation, null))
    }

    fun release(token: String) = synchronized(monitor) {
        check(leases.containsKey(token)) { "Unknown admission lease" }
        check(leases.values.none { it.parent == token }) { "Admission still owns open connections" }
        leases.remove(token)
        if (leases.isEmpty()) unlock()
        monitor.notifyAll()
    }

    private fun unlock() {
        try { osLock?.release() } finally {
            osLock = null
            descriptor?.close()
            descriptor = null
        }
    }
}
