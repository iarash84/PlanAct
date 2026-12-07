package com.iarash.planact

import org.junit.Assert.*
import org.junit.Test
import java.nio.file.Files
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

class StartupRuntimeTest {
    @Test fun alarmWorkerWaitsForStartupExclusiveWithoutBlockingCaller() {
        val root = Files.createTempDirectory("alarm-startup-").toFile()
        val broker = DatabaseAdmission(root)
        val exclusive = broker.acquire(exclusive = true)
        val entered = CountDownLatch(1)
        val finished = CountDownLatch(1)
        val failure = AtomicReference<Throwable?>()
        val caller = Thread.currentThread()
        AlarmPlaybackWorker.execute {
            try {
                assertNotSame(caller, Thread.currentThread())
                entered.countDown()
                broker.acquire(timeoutMillis = 2000).use { }
            } catch (error: Throwable) { failure.set(error) }
            finally { finished.countDown() }
        }
        try {
            assertTrue(entered.await(1, TimeUnit.SECONDS))
            assertFalse(finished.await(50, TimeUnit.MILLISECONDS))
        } finally { exclusive.close() }
        assertTrue(finished.await(3, TimeUnit.SECONDS))
        try { failure.get()?.let { throw AssertionError(it) } }
        finally { root.deleteRecursively() }
    }

    @Test fun detachedOwnerNormalReleaseAllowsStartupAgain() {
        val state = SmsRuntimeOwnership()
        val engine = Any()
        assertTrue(state.acquire(engine))
        state.detach(engine)
        assertTrue(state.busy)
        assertTrue(state.blocked)
        assertFalse(state.acquire(Any()))
        state.release(engine)
        assertFalse(state.busy)
        assertFalse(state.blocked)
        assertTrue(state.acquire(Any()))
    }

    @Test fun wrongEngineCannotClearDetachedOwner() {
        val state = SmsRuntimeOwnership()
        val engine = Any()
        state.acquire(engine)
        state.detach(engine)
        try { state.release(Any()); fail("Wrong owner must reject") }
        catch (_: IllegalStateException) { }
        assertTrue(state.busy)
        assertTrue(state.blocked)
    }

    @Test fun unrelatedActivityDetachDoesNotPoisonOwner() {
        val state = SmsRuntimeOwnership()
        val engine = Any()
        state.acquire(engine)
        state.detach(Any())
        assertFalse(state.blocked)
        assertTrue(state.busy)
        state.release(engine)
        assertFalse(state.blocked)
    }

    @Test fun normalReleaseNeverClearsWorkerInterruption() {
        val state = SmsRuntimeOwnership()
        val engine = Any()
        state.acquire(engine)
        state.detach(engine)
        state.poison()
        state.release(engine)
        assertFalse(state.busy)
        assertTrue(state.blocked)
        assertFalse(state.acquire(Any()))
    }

    @Test fun pendingClaimsKeepServiceAliveUntilEveryCurrentClaimFinishes() {
        val requests = AlarmClaimRequests()
        val first = requests.begin("a", 1)!!
        val second = requests.begin("b", 1)!!
        assertTrue(requests.hasPending)
        assertTrue(requests.complete(first))
        assertTrue(requests.hasPending)
        assertTrue(requests.complete(second))
        assertFalse(requests.hasPending)
    }

    @Test fun duplicateDoesNotReplaceCurrentClaim() {
        val requests = AlarmClaimRequests()
        val first = requests.begin("a", 1)!!
        assertNull(requests.begin("a", 1))
        assertTrue(requests.complete(first))
    }

    @Test fun oldFailureOrSuccessCannotRetireNewerRequest() {
        val requests = AlarmClaimRequests()
        val old = requests.begin("a", 1)!!
        val newer = requests.begin("a", 2)!!
        assertFalse(requests.complete(old))
        assertFalse(requests.cancel("a", 1))
        assertTrue(requests.hasPending)
        assertTrue(requests.complete(newer))
    }

    @Test fun stopWhileClaimWaitsRejectsLatePlayback() {
        val requests = AlarmClaimRequests()
        val request = requests.begin("a", 1)!!
        assertTrue(requests.cancel("a", 1))
        assertFalse(requests.hasPending)
        assertFalse(requests.complete(request))
    }

    @Test fun destroyedServiceRejectsLateClaimWithoutTouchingNewInstance() {
        val old = AlarmClaimRequests()
        val request = old.begin("a", 1)!!
        old.destroy()
        val newer = AlarmClaimRequests()
        val next = newer.begin("a", 2)!!
        assertFalse(old.complete(request))
        assertNull(old.begin("b", 1))
        assertTrue(newer.hasPending)
        assertTrue(newer.complete(next))
    }
}
