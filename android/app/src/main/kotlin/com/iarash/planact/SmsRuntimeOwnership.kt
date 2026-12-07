package com.iarash.planact

/** Called under SmsBackgroundRuntime's monitor; identity is the engine messenger. */
internal class SmsRuntimeOwnership {
    private var owner: Any? = null
    private var detached = false
    private var interrupted = false
    val busy get() = owner != null
    val blocked get() = interrupted || detached

    fun acquire(candidate: Any): Boolean {
        if (blocked || busy) return false
        owner = candidate
        return true
    }

    fun release(candidate: Any) {
        check(owner === candidate)
        owner = null
        // The same engine has proved normal completion/connection closure.
        detached = false
        // A worker interruption is independent and can never be cleared here.
    }

    fun detach(candidate: Any) {
        if (owner === candidate) detached = true
    }

    fun poison() { interrupted = true }
}
