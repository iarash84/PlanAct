package com.iarash.planact

import org.junit.Assert.*
import org.junit.Test

class GoogleAuthorizationAttemptTest {
    @Test fun duplicateCannotReplaceOwner() {
        val state = GoogleAuthorizationAttempt()
        val id = state.begin()
        try { state.begin(); fail("duplicate accepted") } catch (_: IllegalStateException) { }
        assertTrue(state.owns(id))
    }

    @Test fun lateCompletionCannotFinishRetry() {
        val state = GoogleAuthorizationAttempt()
        val old = state.begin()
        assertTrue(state.finish(old))
        val next = state.begin()
        assertFalse(state.finish(old))
        assertTrue(state.owns(next))
        assertTrue(state.finish(next))
        assertFalse(state.finish(next))
    }

    @Test fun onlyOfficialResolutionMaySurvivePause() {
        val state = GoogleAuthorizationAttempt()
        val id = state.begin()
        assertEquals(id, state.pause())
        assertFalse(state.resolution(id + 1))
        assertTrue(state.resolution(id))
        assertFalse(state.resolution(id))
        assertNull(state.pause())
        assertTrue(state.finish(id))
        val next = state.begin()
        assertEquals(next, state.pause())
    }

    @Test fun recreatedActivityDoesNotReuseRequestIdentity() {
        val first = GoogleAuthorizationAttempt().begin()
        val second = GoogleAuthorizationAttempt().begin()
        assertNotEquals(first, second)
    }
}
