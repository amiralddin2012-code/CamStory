package app.camstory.camera

import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.tanh

/**
 * Android post-record audio processor. Video is copied without re-encoding;
 * only the selected audio track is decoded, processed as PCM16 and re-encoded
 * to AAC before both tracks are muxed into a new MP4.
 */
internal object AudioVideoProcessor {
    fun process(context: Context, sourcePath: String, effectId: String): String {
        if (effectId == "original") return sourcePath
        val source = File(sourcePath)
        require(source.isFile) { "Source video does not exist." }
        val token = System.nanoTime().toString()
        val processedAudio = File(context.cacheDir, "camstory_audio_" + token + ".mp4")
        val output = File(context.cacheDir, "camstory_video_" + token + ".mp4")
        try {
            val encoded = transcodeAudio(source.absolutePath, processedAudio.absolutePath, effectId)
            if (!encoded) return sourcePath
            muxVideoAndAudio(source.absolutePath, processedAudio.absolutePath, output.absolutePath)
            return output.absolutePath
        } catch (error: Throwable) {
            processedAudio.delete()
            output.delete()
            throw error
        } finally {
            processedAudio.delete()
        }
    }

    private fun transcodeAudio(inputPath: String, outputPath: String, effectId: String): Boolean {
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        var encoder: MediaCodec? = null
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        try {
            extractor.setDataSource(inputPath)
            var audioTrack = -1
            for (i in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/")) {
                    audioTrack = i
                    break
                }
            }
            if (audioTrack < 0) return false
            extractor.selectTrack(audioTrack)
            val inputFormat = extractor.getTrackFormat(audioTrack)
            val inputMime = inputFormat.getString(MediaFormat.KEY_MIME)
                ?: throw IllegalStateException("Audio MIME type is missing.")
            val sampleRate = inputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            val channels = inputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            require(channels in 1..2) {
                "This audio preset currently supports mono or stereo source tracks."
            }

            decoder = MediaCodec.createDecoderByType(inputMime)
            decoder.configure(inputFormat, null, null, 0)
            decoder.start()

            val outputFormat = MediaFormat.createAudioFormat(
                MediaFormat.MIMETYPE_AUDIO_AAC, sampleRate, channels
            )
            outputFormat.setInteger(MediaFormat.KEY_AAC_PROFILE, 2)
            outputFormat.setInteger(MediaFormat.KEY_BIT_RATE, 128000)
            outputFormat.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
            encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
            encoder.configure(outputFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            encoder.start()

            muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val dsp = PcmDsp(effectId, sampleRate, channels)
            val decoderInfo = MediaCodec.BufferInfo()
            val encoderInfo = MediaCodec.BufferInfo()
            var decoderInputDone = false
            var decoderOutputDone = false
            var encoderOutputDone = false
            var outputTrack = -1
            var pcmEncoding = AudioFormat.ENCODING_PCM_16BIT

            fun drainEncoder(timeoutUs: Long): Boolean {
                while (true) {
                    val index = encoder!!.dequeueOutputBuffer(encoderInfo, timeoutUs)
                    when {
                        index == MediaCodec.INFO_TRY_AGAIN_LATER -> return false
                        index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            if (muxerStarted) throw IllegalStateException("AAC encoder changed format twice.")
                            outputTrack = muxer!!.addTrack(encoder!!.outputFormat)
                            muxer!!.start()
                            muxerStarted = true
                        }
                        index >= 0 -> {
                            val buffer = encoder!!.getOutputBuffer(index)
                                ?: throw IllegalStateException("AAC output buffer is unavailable.")
                            if ((encoderInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                                encoderInfo.size = 0
                            }
                            if (encoderInfo.size > 0) {
                                check(muxerStarted && outputTrack >= 0) {
                                    "AAC muxer was not initialized before encoded samples."
                                }
                                buffer.position(encoderInfo.offset)
                                buffer.limit(encoderInfo.offset + encoderInfo.size)
                                muxer!!.writeSampleData(outputTrack, buffer, encoderInfo)
                            }
                            val eos = (encoderInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                            encoder!!.releaseOutputBuffer(index, false)
                            if (eos) {
                                encoderOutputDone = true
                                return true
                            }
                        }
                    }
                }
            }

            var guard = 0
            while (!encoderOutputDone) {
                if (++guard > 500000) throw IllegalStateException("Audio codec pipeline timed out.")
                if (!decoderInputDone) {
                    val inputIndex = decoder!!.dequeueInputBuffer(10000)
                    if (inputIndex >= 0) {
                        val inputBuffer = decoder!!.getInputBuffer(inputIndex)
                            ?: throw IllegalStateException("Audio decoder input buffer is unavailable.")
                        inputBuffer.clear()
                        val size = extractor.readSampleData(inputBuffer, 0)
                        if (size < 0) {
                            decoder!!.queueInputBuffer(
                                inputIndex, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM
                            )
                            decoderInputDone = true
                        } else {
                            val pts = extractor.sampleTime.coerceAtLeast(0L)
                            decoder!!.queueInputBuffer(inputIndex, 0, size, pts, extractor.sampleFlags)
                            extractor.advance()
                        }
                    }
                }

                if (!decoderOutputDone) {
                    val outputIndex = decoder!!.dequeueOutputBuffer(decoderInfo, 10000)
                    when {
                        outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            val format = decoder!!.outputFormat
                            if (format.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                                pcmEncoding = format.getInteger(MediaFormat.KEY_PCM_ENCODING)
                            }
                        }
                        outputIndex >= 0 -> {
                            if (decoderInfo.size > 0) {
                                val decoded = decoder!!.getOutputBuffer(outputIndex)
                                    ?: throw IllegalStateException("Decoded PCM buffer is unavailable.")
                                decoded.position(decoderInfo.offset)
                                decoded.limit(decoderInfo.offset + decoderInfo.size)
                                val bytes = ByteArray(decoderInfo.size)
                                decoded.get(bytes)
                                val pcm16 = toPcm16(bytes, pcmEncoding, channels)
                                val effected = dsp.process(pcm16)
                                var pcmOffset = 0
                                while (pcmOffset < effected.size) {
                                    var encoderInputIndex = encoder!!.dequeueInputBuffer(10000)
                                    while (encoderInputIndex < 0) {
                                        drainEncoder(0)
                                        encoderInputIndex = encoder!!.dequeueInputBuffer(10000)
                                    }
                                    val target = encoder!!.getInputBuffer(encoderInputIndex)
                                        ?: throw IllegalStateException("AAC encoder input buffer is unavailable.")
                                    target.clear()
                                    val remaining = effected.size - pcmOffset
                                    val bytesPerFrame = channels * 2
                                    // AAC input must end on a complete interleaved
                                    // PCM frame (all channels), not merely a 16-bit
                                    // sample; otherwise stereo channels can drift.
                                    val available = min(target.remaining(), remaining)
                                    val chunkSize = (available / bytesPerFrame) * bytesPerFrame
                                    check(chunkSize >= bytesPerFrame) {
                                        "AAC encoder input buffer cannot hold one complete PCM frame."
                                    }
                                    check(pcmOffset % bytesPerFrame == 0) {
                                        "PCM chunk offset is not aligned to a complete audio frame."
                                    }
                                    target.put(effected, pcmOffset, chunkSize)
                                    val frameOffset = pcmOffset / bytesPerFrame
                                    val chunkPts = decoderInfo.presentationTimeUs +
                                        frameOffset * 1000000L / sampleRate
                                    encoder!!.queueInputBuffer(
                                        encoderInputIndex, 0, chunkSize, chunkPts, 0
                                    )
                                    pcmOffset += chunkSize
                                }
                            }
                            val eos = (decoderInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                            val pts = decoderInfo.presentationTimeUs
                            decoder!!.releaseOutputBuffer(outputIndex, false)
                            if (eos) {
                                decoderOutputDone = true
                                var encoderInputIndex = encoder!!.dequeueInputBuffer(10000)
                                while (encoderInputIndex < 0) {
                                    drainEncoder(0)
                                    encoderInputIndex = encoder!!.dequeueInputBuffer(10000)
                                }
                                encoder!!.queueInputBuffer(
                                    encoderInputIndex, 0, 0, pts,
                                    MediaCodec.BUFFER_FLAG_END_OF_STREAM
                                )
                            }
                        }
                    }
                }
                drainEncoder(0)
            }
            check(muxerStarted) { "AAC encoder produced no output track." }
            return true
        } finally {
            try { decoder?.stop() } catch (_: Throwable) {}
            try { decoder?.release() } catch (_: Throwable) {}
            try { encoder?.stop() } catch (_: Throwable) {}
            try { encoder?.release() } catch (_: Throwable) {}
            try { if (muxerStarted) muxer?.stop() } catch (_: Throwable) {}
            try { muxer?.release() } catch (_: Throwable) {}
            extractor.release()
        }
    }

    private fun toPcm16(bytes: ByteArray, encoding: Int, channels: Int): ByteArray {
        val bytesPerPcmFrame = channels * 2
        if (encoding != AudioFormat.ENCODING_PCM_FLOAT) {
            val validSize = bytes.size - (bytes.size % bytesPerPcmFrame)
            return if (validSize == bytes.size) bytes else bytes.copyOf(validSize)
        }
        // A float PCM frame contains one 32-bit sample per channel.
        val bytesPerFloatFrame = channels * 4
        val validSize = bytes.size - (bytes.size % bytesPerFloatFrame)
        val samples = validSize / 4
        val output = ByteArray(samples * 2)
        for (i in 0 until samples) {
            val offset = i * 4
            val bits = (bytes[offset].toInt() and 0xff) or
                ((bytes[offset + 1].toInt() and 0xff) shl 8) or
                ((bytes[offset + 2].toInt() and 0xff) shl 16) or
                ((bytes[offset + 3].toInt() and 0xff) shl 24)
            val value = java.lang.Float.intBitsToFloat(bits).coerceIn(-1f, 1f)
            val sample = (value * 32767f).toInt()
            output[i * 2] = sample.toByte()
            output[i * 2 + 1] = (sample shr 8).toByte()
        }
        return output
    }

    private fun muxVideoAndAudio(videoPath: String, audioPath: String, outputPath: String) {
        val video = MediaExtractor()
        val audio = MediaExtractor()
        var muxer: MediaMuxer? = null
        var started = false
        try {
            video.setDataSource(videoPath)
            audio.setDataSource(audioPath)
            var videoTrack = -1
            var audioTrack = -1
            for (i in 0 until video.trackCount) {
                val format = video.getTrackFormat(i)
                if ((format.getString(MediaFormat.KEY_MIME) ?: "").startsWith("video/")) {
                    videoTrack = i
                    break
                }
            }
            for (i in 0 until audio.trackCount) {
                val format = audio.getTrackFormat(i)
                if ((format.getString(MediaFormat.KEY_MIME) ?: "").startsWith("audio/")) {
                    audioTrack = i
                    break
                }
            }
            check(videoTrack >= 0 && audioTrack >= 0) { "Video or processed audio track is missing." }
            video.selectTrack(videoTrack)
            audio.selectTrack(audioTrack)
            val videoFormat = video.getTrackFormat(videoTrack)
            muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            if (videoFormat.containsKey(MediaFormat.KEY_ROTATION)) {
                muxer.setOrientationHint(videoFormat.getInteger(MediaFormat.KEY_ROTATION))
            }
            val outVideoTrack = muxer.addTrack(videoFormat)
            val outAudioTrack = muxer.addTrack(audio.getTrackFormat(audioTrack))
            muxer.start()
            started = true

            val videoBuffer = ByteBuffer.allocateDirect(16 * 1024 * 1024)
            val audioBuffer = ByteBuffer.allocateDirect(1024 * 1024)
            val info = MediaCodec.BufferInfo()
            while (true) {
                val videoTime = if (video.sampleTrackIndex >= 0) video.sampleTime else -1L
                val audioTime = if (audio.sampleTrackIndex >= 0) audio.sampleTime else -1L
                if (videoTime < 0 && audioTime < 0) break
                val takeVideo = audioTime < 0 || (videoTime >= 0 && videoTime <= audioTime)
                val extractor = if (takeVideo) video else audio
                val buffer = if (takeVideo) videoBuffer else audioBuffer
                val targetTrack = if (takeVideo) outVideoTrack else outAudioTrack
                buffer.clear()
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) {
                    extractor.advance()
                    continue
                }
                info.set(0, size, extractor.sampleTime, extractor.sampleFlags)
                muxer.writeSampleData(targetTrack, buffer, info)
                extractor.advance()
            }
        } finally {
            try { if (started) muxer?.stop() } catch (_: Throwable) {}
            try { muxer?.release() } catch (_: Throwable) {}
            video.release()
            audio.release()
        }
    }
}

private class PcmDsp(
    private val effectId: String,
    private val sampleRate: Int,
    private val channels: Int
) {
    private val delayFrames = max(1, sampleRate * (if (effectId == "echo") 180 else 42) / 1000)
    private val delay = DoubleArray(max(2, delayFrames * channels))
    private var delayIndex = 0
    private val low = DoubleArray(channels)
    private val previous = DoubleArray(channels)
    private val previousInput = DoubleArray(channels)
    private val lowPass = DoubleArray(channels)
    private val maxChorusFrames = max(2, sampleRate * 35 / 1000)
    private val chorus = DoubleArray(maxChorusFrames * channels)
    private var chorusIndex = 0
    private var frameIndex = 0L

    fun process(input: ByteArray): ByteArray {
        val count = input.size / 2
        val output = ByteArray(count * 2)
        for (i in 0 until count) {
            val sample = (((input[i * 2 + 1].toInt() shl 8) or
                (input[i * 2].toInt() and 0xff)).toShort()).toInt().toDouble()
            val channel = i % channels
            val value = when (effectId) {
                "echo", "reverb" -> {
                    val delayed = delay[delayIndex]
                    val wet = if (effectId == "echo") 0.32 else 0.24
                    val feedback = if (effectId == "echo") 0.12 else 0.28
                    delay[delayIndex] = sample + delayed * feedback
                    delayIndex = (delayIndex + 1) % delay.size
                    sample + delayed * wet
                }
                "bass" -> {
                    low[channel] += (sample - low[channel]) * 0.055
                    sample + low[channel] * 0.72
                }
                "radio" -> {
                    val high = sample - previous[channel] * 0.92
                    previous[channel] = sample
                    tanh(high / 9000.0) * 18000.0
                }
                "vintage" -> tanh(sample / 26000.0) * 30000.0
                "chorus" -> {
                    val frame = frameIndex
                    val lfo = (sin(2.0 * PI * frame / (sampleRate * 0.7)) + 1.0) / 2.0
                    val frames = (sampleRate * (0.012 + 0.016 * lfo)).toInt().coerceIn(1, maxChorusFrames - 1)
                    val read = (chorusIndex - frames * channels + chorus.size) % chorus.size
                    val delayed = chorus[read]
                    chorus[chorusIndex] = sample
                    chorusIndex = (chorusIndex + 1) % chorus.size
                    if (channel == channels - 1) frameIndex++
                    sample * 0.78 + delayed * 0.42
                }
                "telephone" -> {
                    val highAlpha = exp(-2.0 * PI * 280.0 / sampleRate)
                    val lowAlpha = 1.0 - exp(-2.0 * PI * 3400.0 / sampleRate)
                    val high = highAlpha * (lowPass[channel] + sample - previousInput[channel])
                    previousInput[channel] = sample
                    lowPass[channel] += (high - lowPass[channel]) * lowAlpha
                    tanh(lowPass[channel] / 15000.0) * 24500.0
                }
                "robot" -> {
                    val carrier = sin(2.0 * PI * 42.0 * frameIndex / sampleRate)
                    if (channel == channels - 1) frameIndex++
                    sample * carrier * 1.65
                }
                "distortion" -> tanh(sample / 8500.0) * 28500.0
                else -> sample
            }
            val clipped = value.toInt().coerceIn(-32768, 32767)
            output[i * 2] = clipped.toByte()
            output[i * 2 + 1] = (clipped shr 8).toByte()
        }
        return output
    }
}
