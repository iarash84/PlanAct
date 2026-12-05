package com.iarash.planact

import org.junit.Assert.*
import org.junit.Test
import java.io.File
import java.io.RandomAccessFile
import java.nio.file.Files
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

class DatabaseAdmissionTest {
    private fun fixture(action: (File, DatabaseAdmission) -> Unit) {
        val root = Files.createTempDirectory("planact-admission-").toFile()
        try { action(root, DatabaseAdmission(root)) } finally { root.deleteRecursively() }
    }
    private fun rejected(action: () -> Unit) {
        try { action(); fail("Admission must reject") } catch (_: IllegalStateException) { }
    }

    @Test fun sharedReadersAggregateWithoutFileLockOverlap() = fixture { _, broker ->
        val first = broker.acquire()
        val second = broker.acquire()
        assertEquals(first.generation, second.generation)
        rejected { broker.acquire(exclusive = true, timeoutMillis = 15) }
        first.close()
        rejected { broker.acquire(exclusive = true, timeoutMillis = 15) }
        second.close()
        broker.acquire(exclusive = true).close()
    }

    @Test fun exclusiveWaitsForLastReaderAndRejectsLateReaders() = fixture { _, broker ->
        val reader = broker.acquire()
        val started = CountDownLatch(1)
        val admitted = AtomicBoolean(false)
        val writer = Thread {
            started.countDown()
            broker.acquire(exclusive = true).use { admitted.set(true) }
        }
        writer.start()
        assertTrue(started.await(1, TimeUnit.SECONDS))
        Thread.sleep(50)
        assertFalse(admitted.get())
        rejected { broker.acquire(timeoutMillis = 15) }
        reader.close()
        writer.join(2000)
        assertFalse(writer.isAlive)
        assertTrue(admitted.get())
    }

    @Test fun parentCapabilitiesCannotUpgradeOrOutliveTheirChildren() = fixture { _, broker ->
        val parent = broker.acquire(exclusive = true)
        val child = broker.acquire(parent = parent.token)
        rejected { parent.close() }
        rejected { broker.beginReplacement(parent.token) }
        rejected { broker.acquire(exclusive = true, parent = parent.token) }
        child.close()
        assertEquals(1, broker.beginReplacement(parent.token))
        broker.acquire(parent = parent.token).close()
        broker.commitReplacement(parent.token)
        parent.close()
        rejected { broker.acquire(parent = parent.token) }
    }

    object DatabaseAdmissionProcess {
        @JvmStatic fun main(args: Array<String>) {
            val broker = DatabaseAdmission(File(args[0]))
            val lease = broker.acquire(exclusive = true)
            broker.beginReplacement(lease.token)
            println("ready")
            System.out.flush()
            Thread.sleep(60000)
            lease.close()
        }
    }

    @Test fun interruptedReplacementBlocksOrdinaryOpenAndColdRecoveryAdvancesGeneration() = fixture { root, broker ->
        val old = broker.acquire(exclusive = true)
        assertEquals(1, broker.beginReplacement(old.token))
        old.close() // Simulate process death: kernel unlock, durable owner remains.
        val cold = DatabaseAdmission(root)
        rejected { cold.acquire() }
        val recovery = cold.acquire(exclusive = true, recovery = true)
        assertEquals(1, recovery.generation)
        assertEquals(2, cold.beginReplacement(recovery.token))
        cold.acquire(parent = recovery.token).close()
        cold.commitReplacement(recovery.token)
        recovery.close()
        cold.acquire().use { assertEquals(2, it.generation) }
    }

    @Test fun separateBrokerOverlapIsBoundedAndDoesNotStealKernelLock() = fixture { root, broker ->
        broker.acquire().use {
            val competing = DatabaseAdmission(root)
            rejected { competing.acquire(exclusive = true, timeoutMillis = 25) }
        }
        DatabaseAdmission(root).acquire(exclusive = true).close()
    }

    @Test fun externalChannelLockIsRespected() = fixture { root, broker ->
        broker.acquire().close()
        RandomAccessFile(File(root, "database.lock"), "rw").use { file ->
            file.channel.lock().use {
                rejected { broker.acquire(timeoutMillis = 25) }
            }
        }
        broker.acquire().close()
    }

    @Test fun kernelExclusionAndAbandonedReplacementSurviveActualProcessDeath() = fixture { root, broker ->
        val classes = listOf(DatabaseAdmissionProcess::class.java, DatabaseAdmission::class.java,
            kotlin.Unit::class.java).map { File(it.protectionDomain.codeSource.location.toURI()).path }
            .distinct().joinToString(File.pathSeparator)
        val java = File(System.getProperty("java.home"), "bin/java").path
        val child = ProcessBuilder(java, "-cp", classes, DatabaseAdmissionProcess::class.java.name,
            root.path).redirectErrorStream(true).start()
        try {
            assertEquals("ready", child.inputStream.bufferedReader().readLine())
            rejected { broker.acquire(timeoutMillis = 50) }
            rejected { broker.acquire(exclusive = true, recovery = true, timeoutMillis = 50) }
        } finally {
            child.destroyForcibly()
            assertTrue(child.waitFor(5, TimeUnit.SECONDS))
        }
        rejected { broker.acquire(timeoutMillis = 50) }
        broker.acquire(exclusive = true, recovery = true).use { lease ->
            assertEquals(1L, lease.generation)
            broker.commitReplacement(lease.token)
        }
        broker.acquire().use { assertEquals(1L, it.generation) }
    }

    @Test fun corruptDurableStateFailsClosedAndReleasesUnissuedLock() = fixture { root, broker ->
        broker.acquire().close()
        File(root, "generation").writeText("invalid")
        rejected { broker.acquire() }
        RandomAccessFile(File(root, "database.lock"), "rw").use { file ->
            file.channel.tryLock().use { assertNotNull(it) }
        }
    }
}
