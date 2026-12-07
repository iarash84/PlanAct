package com.iarash.planact

import java.nio.ByteBuffer

/** Fixed-size local wrapping record. Not the portable cloud envelope. */
internal class CloudKeyRecord(val id: ByteArray, val nonce: ByteArray, val ciphertext: ByteArray) {
    init {
        require(id.size == 22 && id.all { byte ->
            val c = byte.toInt()
            c in 65..90 || c in 97..122 || c in 48..57 || c == 45 || c == 95
        }) { "invalid_data" }
        require(nonce.size == 12 && ciphertext.size == 48) { "invalid_data" }
    }

    fun encode(): ByteArray = ByteBuffer.allocate(SIZE).putInt(1)
        .put(id).put(nonce).put(ciphertext).array()

    companion object {
        const val SIZE = 86
        fun decode(bytes: ByteArray): CloudKeyRecord {
            require(bytes.size == SIZE) { "key_missing" }
            val buffer = ByteBuffer.wrap(bytes)
            require(buffer.int == 1) { "key_missing" }
            return CloudKeyRecord(
                ByteArray(22).also { buffer.get(it) },
                ByteArray(12).also { buffer.get(it) },
                ByteArray(48).also { buffer.get(it) }
            )
        }
    }
}
