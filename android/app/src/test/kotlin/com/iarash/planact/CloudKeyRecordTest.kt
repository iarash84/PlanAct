package com.iarash.planact

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class CloudKeyRecordTest {
    private fun record() = CloudKeyRecord(
        "AAAAAAAAAAAAAAAAAAAAAA".toByteArray(), ByteArray(12) { it.toByte() },
        ByteArray(48) { (it + 10).toByte() }
    )

    @Test fun roundTripPreservesAllAuthenticatedMaterial() {
        val original = record()
        val encoded = original.encode()
        assertEquals(86, encoded.size)
        val decoded = CloudKeyRecord.decode(encoded)
        assertArrayEquals(original.id, decoded.id)
        assertArrayEquals(original.nonce, decoded.nonce)
        assertArrayEquals(original.ciphertext, decoded.ciphertext)
    }

    @Test fun rejectsEveryTruncationAndTrailingByte() {
        val bytes = record().encode()
        for (size in 0 until bytes.size) {
            assertThrows(IllegalArgumentException::class.java) {
                CloudKeyRecord.decode(bytes.copyOf(size))
            }
        }
        assertThrows(IllegalArgumentException::class.java) {
            CloudKeyRecord.decode(bytes + byteArrayOf(0))
        }
    }

    @Test fun rejectsFutureVersionAndMalformedIdentifier() {
        val version = record().encode().also { it[3] = 2 }
        assertThrows(IllegalArgumentException::class.java) { CloudKeyRecord.decode(version) }
        val identifier = record().encode().also { it[4] = '/'.code.toByte() }
        assertThrows(IllegalArgumentException::class.java) { CloudKeyRecord.decode(identifier) }
    }
}
