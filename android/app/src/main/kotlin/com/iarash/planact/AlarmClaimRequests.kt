package com.iarash.planact

/** Main-thread request lifetime, independent of the blocking admission worker. */
internal class AlarmClaimRequests {
    class Request(val id: String, val at: Long)
    private val current = mutableMapOf<String, Request>()
    private val pending = mutableSetOf<Request>()
    private var alive = true
    val hasPending get() = pending.isNotEmpty()

    fun begin(id: String, at: Long): Request? {
        if (!alive || current[id]?.at == at) return null
        return Request(id, at).also {
            current[id]?.let(pending::remove)
            current[id] = it
            pending.add(it)
        }
    }

    fun complete(request: Request): Boolean {
        pending.remove(request)
        return alive && current[request.id] === request
    }

    fun cancel(id: String, at: Long? = null): Boolean {
        val request = current[id] ?: return false
        if (at != null && request.at != at) return false
        current.remove(id)
        pending.remove(request)
        return true
    }

    fun destroy() {
        alive = false
        current.clear()
        pending.clear()
    }
}
