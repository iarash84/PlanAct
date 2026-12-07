package com.iarash.planact

import org.junit.Assert.assertEquals
import org.junit.Test

class TodayWidgetRefreshTest {
    @Test fun requestsOnlyReachTheCurrentLiveOwner() {
        val first = Any()
        val second = Any()
        var firstCalls = 0
        var secondCalls = 0
        TodayWidgetRefresh.request()
        TodayWidgetRefresh.bind(first) { firstCalls++ }
        TodayWidgetRefresh.request()
        TodayWidgetRefresh.bind(second) { secondCalls++ }
        TodayWidgetRefresh.unbind(first)
        TodayWidgetRefresh.request()
        TodayWidgetRefresh.unbind(second)
        TodayWidgetRefresh.request()
        assertEquals(1, firstCalls)
        assertEquals(1, secondCalls)
    }
}
