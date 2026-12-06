package com.iarash.planact

/** A live foreground listener only; never starts an engine or reads personal data. */
internal object TodayWidgetRefresh {
    private var owner: Any? = null
    private var listener: (() -> Unit)? = null

    fun bind(owner: Any, listener: () -> Unit) {
        this.owner = owner
        this.listener = listener
    }

    fun unbind(owner: Any) {
        if (this.owner !== owner) return
        this.owner = null
        listener = null
    }

    fun request() {
        listener?.invoke()
    }
}
