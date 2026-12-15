package com.iarash.planact

/** Main-thread ownership only; late SDK callbacks cannot finish a newer attempt. */
internal class GoogleAuthorizationAttempt {
    companion object {
        private var sequence = 12000
    }
    var current: Int? = null
        private set
    private var resolving = false

    fun begin(): Int {
        check(current == null) { "authorization_busy" }
        check(sequence < 60000) { "authorization_unavailable" }
        return (++sequence).also { current = it; resolving = false }
    }

    fun owns(id: Int) = current == id

    fun resolution(id: Int): Boolean {
        if (!owns(id) || resolving) return false
        resolving = true
        return true
    }

    fun pause(): Int? = if (resolving) null else current

    fun finish(id: Int): Boolean {
        if (!owns(id)) return false
        current = null
        resolving = false
        return true
    }
}
