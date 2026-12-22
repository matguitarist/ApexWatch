package io.github.matguitarist.apexwatch.core

import java.io.ByteArrayOutputStream

/** One field of a protobuf message: a number, or bytes. */
class ProtoField(val number: Int, val varint: Long?, val bytes: ByteArray?) {
    val int: Int? get() = varint?.let { if (it < 0 || it > Int.MAX_VALUE) Int.MAX_VALUE else it.toInt() }
    val text: String? get() = bytes?.toString(Charsets.UTF_8)
}

object Protobuf {
    fun decode(data: ByteArray): List<ProtoField> {
        val fields = mutableListOf<ProtoField>()
        var i = 0
        fun varint(): Long? {
            var result = 0L
            var shift = 0
            while (i < data.size && shift < 64) {
                val b = data[i++].toInt()
                result = result or ((b and 0x7F).toLong() shl shift)
                if (b and 0x80 == 0) return result
                shift += 7
            }
            return null
        }
        while (i < data.size) {
            val tag = varint() ?: break
            val number = (tag ushr 3).toInt()
            when ((tag and 7).toInt()) {
                0 -> fields += ProtoField(number, varint() ?: return fields, null)
                2 -> {
                    val length = varint() ?: return fields
                    if (length < 0 || length > data.size - i) return fields
                    fields += ProtoField(number, null, data.copyOfRange(i, i + length.toInt()))
                    i += length.toInt()
                }
                1 -> i += 8
                5 -> i += 4
                else -> return fields
            }
        }
        return fields
    }
}

/** Writes a message. As in proto3, zeros and empty text are left out unless forced. */
class ProtoWriter {
    private val out = ByteArrayOutputStream()

    fun number(field: Int, value: Int, always: Boolean = false) = apply {
        if (value != 0 || always) {
            varint((field shl 3).toLong())
            varint(value.toLong()) // a negative int32 takes ten bytes, as protobuf wants
        }
    }

    fun long(field: Int, value: Long) = apply { varint((field shl 3).toLong()); varint(value) }

    fun text(field: Int, value: String, maxBytes: Int) = apply {
        if (value.isNotEmpty()) bytes(field, value.clipped(maxBytes).toByteArray())
    }

    fun message(field: Int, build: ProtoWriter.() -> Unit) = bytes(field, ProtoWriter().apply(build).toByteArray())

    fun toByteArray(): ByteArray = out.toByteArray()

    private fun bytes(field: Int, value: ByteArray) = apply {
        varint(((field shl 3) or 2).toLong())
        varint(value.size.toLong())
        out.write(value)
    }

    private fun varint(value: Long) {
        var v = value
        while (v and 0x7FL.inv() != 0L) {
            out.write(((v and 0x7F) or 0x80).toInt())
            v = v ushr 7
        }
        out.write(v.toInt())
    }
}

/** At most this many UTF-8 bytes, never half a character. */
fun String.clipped(maxBytes: Int): String {
    var bytes = 0
    var i = 0
    while (i < length) {
        val c = codePointAt(i)
        bytes += when { c < 0x80 -> 1; c < 0x800 -> 2; c < 0x10000 -> 3; else -> 4 }
        if (bytes > maxBytes) return substring(0, i)
        i += Character.charCount(c)
    }
    return this
}

/** A message on the wire: EA, length, id, protobuf, EF. */
class EAFrame(val id: Int, val payload: ByteArray = ByteArray(0)) {
    constructor(id: Int, build: ProtoWriter.() -> Unit) : this(id, ProtoWriter().apply(build).toByteArray())

    fun encode(): ByteArray {
        val length = payload.size + 2
        val head = byteArrayOf(0xEA.toByte(), length.toByte(), (length shr 8).toByte(), id.toByte(), (id shr 8).toByte())
        return head + payload + 0xEF.toByte()
    }

    /** The numeric fields; a missing one is 0. */
    val fields: Fields by lazy { Fields(payload) }

    override fun equals(other: Any?) = other is EAFrame && other.id == id && other.payload.contentEquals(payload)
    override fun hashCode() = 31 * id + payload.contentHashCode()
    override fun toString() = "$id ${payload.hex()}"

    companion object {
        fun read(id: Int) = EAFrame(2) { number(1, id) }
    }
}

class Fields(data: ByteArray) {
    private val values = Protobuf.decode(data).mapNotNull { f -> f.int?.let { f.number to it } }.toMap()
    operator fun get(number: Int) = values[number] ?: 0
}

/** Joins the pieces of one channel into frames, and skips bytes that belong to no frame. */
class FrameBuffer {
    private var bytes = ByteArray(0)

    fun append(piece: ByteArray): List<EAFrame> {
        bytes += piece
        val frames = mutableListOf<EAFrame>()
        while (true) {
            val start = bytes.indexOf(0xEA.toByte())
            if (start < 0) { bytes = ByteArray(0); return frames }
            if (start > 0) bytes = bytes.copyOfRange(start, bytes.size)
            if (bytes.size < 3) return frames
            val length = (bytes[1].toInt() and 0xFF) or ((bytes[2].toInt() and 0xFF) shl 8)
            val total = length + 4
            if (bytes.size < total) return frames
            if (length >= 2 && bytes[total - 1] == 0xEF.toByte()) {
                val id = (bytes[3].toInt() and 0xFF) or ((bytes[4].toInt() and 0xFF) shl 8)
                frames += EAFrame(id, bytes.copyOfRange(5, total - 1))
                bytes = bytes.copyOfRange(total, bytes.size)
            } else {
                bytes = bytes.copyOfRange(1, bytes.size) // broken: look for the next start byte
            }
        }
    }
}

fun ByteArray.hex() = joinToString("") { "%02x".format(it) }

fun String.unhex(): ByteArray? {
    if (length % 2 != 0) return null
    return ByteArray(length / 2) { substring(it * 2, it * 2 + 2).toIntOrNull(16)?.toByte() ?: return null }
}
