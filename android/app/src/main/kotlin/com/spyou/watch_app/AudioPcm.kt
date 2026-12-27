package com.spyou.watch_app

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import android.util.Log
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt

/**
 * Decodes a stretch of a file's sound to mono PCM at a low sample rate.
 *
 * The player hands its audio to SurfaceFlinger through MediaCodec and never
 * sees the samples, so subtitle sync by ear needs its own decode. Only the
 * speech detector uses the result, and that wants 16 kHz mono, so this decodes
 * with the platform's own codec and then throws away everything above the
 * detector's band by resampling.
 *
 * Works on a local path, a content:// document or an http(s) URL with headers,
 * because a stream's sound is the same sound.
 */
object AudioPcm {
    private const val TAG = "AudioPcm"

    /** How much decoded sound is kept: listening windows are 45 s. */
    private const val MAX_SECONDS = 60.0

    /**
     * @return little-endian 16-bit mono samples at [targetRate], starting at
     * [startMs] in the file, or null when the file has no decodable audio.
     */
    fun decode(
        context: Context,
        source: String,
        headers: Map<String, String>?,
        startMs: Long,
        seconds: Double,
        targetRate: Int = 16000,
    ): ByteArray? {
        val want = seconds.coerceIn(1.0, MAX_SECONDS)
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            open(extractor, context, source, headers)
            val track = firstAudioTrack(extractor)
            if (track < 0) {
                Log.w(TAG, "no audio track in $source")
                return null
            }
            extractor.selectTrack(track)
            val format = extractor.getTrackFormat(track)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: return null
            val startUs = startMs.coerceAtLeast(0) * 1000L
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val pcm = Collector(startUs, want, targetRate)
            drain(extractor, codec!!, pcm)
            if (!pcm.any()) {
                Log.w(TAG, "decoded no samples for $source at ${startMs}ms")
                return null
            }
            return pcm.resample()
        } catch (e: Exception) {
            Log.w(TAG, "decode failed for $source at ${startMs}ms: ${e.message}")
            return null
        } finally {
            try {
                codec?.stop()
            } catch (_: Exception) {
            }
            try {
                codec?.release()
            } catch (_: Exception) {
            }
            try {
                extractor.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun open(
        extractor: MediaExtractor,
        context: Context,
        source: String,
        headers: Map<String, String>?,
    ) {
        when {
            source.startsWith("http") ->
                extractor.setDataSource(source, headers ?: emptyMap())

            source.startsWith("content://") ->
                extractor.setDataSource(context, Uri.parse(source), null)

            source.startsWith("file://") ->
                extractor.setDataSource(source.removePrefix("file://"))

            else -> extractor.setDataSource(source)
        }
    }

    private fun firstAudioTrack(extractor: MediaExtractor): Int {
        for (i in 0 until extractor.trackCount) {
            val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME)
            if (mime != null && mime.startsWith("audio/")) return i
        }
        return -1
    }

    /**
     * Feeds the decoder until the wanted stretch is decoded. Output is
     * positioned by its own presentation timestamp, so a seek that landed on an
     * earlier sync frame leaves no leading sound in the result.
     */
    private fun drain(extractor: MediaExtractor, codec: MediaCodec, pcm: Collector) {
        val info = MediaCodec.BufferInfo()
        var inputDone = false
        var rate = 0
        var channels = 1
        var isFloat = false
        val deadlineUs = pcm.startUs + (pcm.seconds * 1e6).toLong() + 1_000_000L
        var guard = 0
        while (!pcm.full()) {
            if (!inputDone) {
                val index = codec.dequeueInputBuffer(10_000)
                if (index >= 0) {
                    val buffer = codec.getInputBuffer(index)!!
                    val size = extractor.readSampleData(buffer, 0)
                    if (size < 0) {
                        codec.queueInputBuffer(
                            index,
                            0,
                            0,
                            0,
                            MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                        )
                        inputDone = true
                    } else {
                        val pts = extractor.sampleTime
                        codec.queueInputBuffer(index, 0, size, pts, 0)
                        extractor.advance()
                        if (pts > deadlineUs) inputDone = true
                    }
                }
            }
            var progress = false
            while (true) {
                val index = codec.dequeueOutputBuffer(info, 0)
                if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val out = codec.outputFormat
                    rate = out.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    channels = out.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    if (out.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                        isFloat =
                            out.getInteger(MediaFormat.KEY_PCM_ENCODING) ==
                                android.media.AudioFormat.ENCODING_PCM_FLOAT
                    }
                    pcm.configure(rate, channels)
                    continue
                }
                if (index == MediaCodec.INFO_TRY_AGAIN_LATER) break
                if (index < 0) break
                progress = true
                if (info.size > 0 && rate > 0) {
                    val buffer = codec.getOutputBuffer(index)!!
                    buffer.position(info.offset)
                    buffer.limit(info.offset + info.size)
                    pcm.add(buffer, info.presentationTimeUs, isFloat)
                }
                codec.releaseOutputBuffer(index, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                    inputDone = true
                    break
                }
            }
            guard++
            if (inputDone && !progress) break
            if (guard > 200_000) break
        }
    }

    /** Mono samples at the decoder's rate, placed by timestamp. */
    private class Collector(val startUs: Long, val seconds: Double, val target: Int) {
        private var rate = 0
        private var mono = FloatArray(0)
        private var wrote = false

        fun configure(rate: Int, channels: Int) {
            this.rate = rate
            val cap = ((seconds + 2.0) * rate).toInt().coerceAtLeast(1)
            mono = FloatArray(cap)
        }

        fun any(): Boolean = wrote && rate > 0

        fun full(): Boolean = wrote && offsetAt(startUs + (seconds * 1e6).toLong()) >= mono.size

        fun offsetAt(ptsUs: Long): Int {
            if (rate == 0) return 0
            val at = ((ptsUs - startUs) / 1_000_000.0 * rate).toInt()
            return at
        }

        fun add(buffer: ByteBuffer, ptsUs: Long, isFloat: Boolean) {
            if (rate == 0) return
            val at = offsetAt(ptsUs)
            val order = ByteOrder.LITTLE_ENDIAN
            buffer.order(order)
            val frames: Int
            val read: (Int) -> Float
            if (isFloat) {
                frames = buffer.remaining() / 4
                read = { buffer.getFloat() }
            } else {
                frames = buffer.remaining() / 2
                read = { buffer.getShort().toFloat() / 32768f }
            }
            for (i in 0 until frames) {
                val v = read(i)
                val out = at + i
                if (out < 0) continue
                if (out >= mono.size) break
                if (mono[out] == 0f) mono[out] = v else mono[out] = (mono[out] + v) / 2f
                wrote = true
            }
        }

        /** Linear interpolation down to [target], as little-endian int16. */
        fun resample(): ByteArray {
            val count = (seconds * target).toInt().coerceAtLeast(1)
            val out = ByteArray(count * 2)
            val step = rate.toDouble() / target
            val b = ByteBuffer.wrap(out).order(ByteOrder.LITTLE_ENDIAN)
            var pos = 0.0
            for (i in 0 until count) {
                val i0 = pos.toInt()
                val i1 = (i0 + 1).coerceAtMost(mono.size - 1)
                val t = pos - i0
                val v =
                    if (i0 >= mono.size) 0f
                    else mono[i0] * (1 - t).toFloat() + mono[i1] * t.toFloat()
                val clamped = v.coerceIn(-1f, 1f)
                b.putShort((clamped * 32767f).roundToInt().toShort())
                pos += step
            }
            return out
        }
    }
}
