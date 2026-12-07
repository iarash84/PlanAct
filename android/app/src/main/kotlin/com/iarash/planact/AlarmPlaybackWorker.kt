package com.iarash.planact

import java.util.concurrent.Executors

/** Never shut down on Service destruction: admitted connections must close normally. */
internal object AlarmPlaybackWorker {
    private val executor = Executors.newSingleThreadExecutor()
    fun execute(action: () -> Unit) { executor.execute(action) }
}
